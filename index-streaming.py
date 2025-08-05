import json
import boto3
import os
from datetime import datetime

# Initialize AWS clients
bedrock = boto3.client('bedrock-runtime', region_name=os.environ.get('BEDROCK_REGION', 'us-east-1'))
s3 = boto3.client('s3')

def lambda_handler(event, context):
    """Simple chat handler with streaming support"""
    
    # Handle CORS preflight
    if event.get('httpMethod') == 'OPTIONS':
        return {
            'statusCode': 200,
            'headers': {
                'Access-Control-Allow-Origin': '*',
                'Access-Control-Allow-Headers': 'Content-Type',
                'Access-Control-Allow-Methods': 'GET,POST,OPTIONS'
            },
            'body': ''
        }
    
    try:
        # Parse request body
        if event.get('body'):
            body = json.loads(event['body'])
        else:
            body = event
        
        user_message = body.get('message', '')
        stream_requested = body.get('stream', False)
        
        if not user_message:
            return create_response(400, {'error': 'Message is required'})
        
        print(f"Processing message: {user_message}, streaming: {stream_requested}")
        
        # Get sample documents from S3 (simplified)
        sample_docs = get_sample_documents()
        
        # Generate response using Bedrock
        if stream_requested:
            return generate_streaming_response(user_message, sample_docs, context)
        else:
            response = generate_bedrock_response(user_message, sample_docs)
            return create_response(200, {
                'response': response,
                'timestamp': datetime.now().isoformat(),
                'demo': True
            })
        
    except Exception as e:
        print(f"Error: {str(e)}")
        return create_response(500, {'error': f'Internal server error: {str(e)}'})

def generate_streaming_response(query, docs, context):
    """Generate streaming response using Bedrock converse_stream"""
    try:
        # Build context from documents
        doc_context = "\n".join([
            f"Document: {doc['title']}\nContent: {doc['content']}\nSource: {doc['source']}\n"
            for doc in docs
        ])
        
        # Build MSU-specific prompt
        system_prompt = """You are the MSU Research Assistant, designed to help Michigan State University community members with research-related questions, grant opportunities, university policies, and connecting researchers with resources.

Always maintain a friendly, professional tone appropriate for the MSU community. If you don't have enough information to answer completely, suggest contacting MSU Research and Innovation office or other relevant MSU departments."""

        user_prompt = f"""Context from MSU knowledge base:
{doc_context}

User question: {query}

Please provide a helpful, accurate response based on the MSU-specific information provided."""

        # Use converse_stream for streaming response
        response = bedrock.converse_stream(
            modelId='anthropic.claude-3-haiku-20240307-v1:0',
            messages=[
                {
                    'role': 'user',
                    'content': [{'text': user_prompt}]
                }
            ],
            system=[{'text': system_prompt}],
            inferenceConfig={
                'maxTokens': 1000,
                'temperature': 0.1
            }
        )
        
        # Process streaming response
        def generate():
            yield 'data: {"type": "start"}\n\n'
            
            full_response = ""
            for event in response['stream']:
                if 'contentBlockDelta' in event:
                    delta = event['contentBlockDelta']['delta']
                    if 'text' in delta:
                        text_chunk = delta['text']
                        full_response += text_chunk
                        
                        # Send chunk to client
                        chunk_data = {
                            'type': 'chunk',
                            'text': text_chunk,
                            'timestamp': datetime.now().isoformat()
                        }
                        yield f'data: {json.dumps(chunk_data)}\n\n'
                
                elif 'messageStop' in event:
                    # Send completion signal
                    end_data = {
                        'type': 'end',
                        'full_response': full_response,
                        'timestamp': datetime.now().isoformat(),
                        'demo': True
                    }
                    yield f'data: {json.dumps(end_data)}\n\n'
                    break
        
        # Return streaming response
        return {
            'statusCode': 200,
            'headers': {
                'Content-Type': 'text/event-stream',
                'Cache-Control': 'no-cache',
                'Connection': 'keep-alive',
                'Access-Control-Allow-Origin': '*',
                'Access-Control-Allow-Headers': 'Content-Type',
                'Access-Control-Allow-Methods': 'GET,POST,OPTIONS'
            },
            'body': generate(),
            'isBase64Encoded': False
        }
        
    except Exception as e:
        print(f"Streaming error: {str(e)}")
        # Fallback to regular response
        fallback_response = f"I apologize, but I'm having trouble with the streaming response. Error: {str(e)}. Please try again later or contact MSU IT support."
        return create_response(200, {
            'response': fallback_response,
            'timestamp': datetime.now().isoformat(),
            'demo': True,
            'streaming_error': True
        })

def get_sample_documents():
    """Get sample documents for context (simplified)"""
    try:
        bucket_name = os.environ.get('DOCUMENTS_BUCKET')
        
        # List objects in bucket
        response = s3.list_objects_v2(Bucket=bucket_name, MaxKeys=5)
        
        documents = []
        for obj in response.get('Contents', []):
            try:
                # Get object content
                content_response = s3.get_object(Bucket=bucket_name, Key=obj['Key'])
                content = content_response['Body'].read().decode('utf-8')
                
                documents.append({
                    'title': obj['Key'],
                    'content': content[:1000],  # First 1000 chars
                    'source': f"s3://{bucket_name}/{obj['Key']}"
                })
            except Exception as e:
                print(f"Error reading {obj['Key']}: {str(e)}")
                continue
        
        # If no documents in S3, return sample MSU content
        if not documents:
            documents = [
                {
                    'title': 'MSU Research Policies',
                    'content': 'Michigan State University provides comprehensive research support including grant opportunities, compliance guidance, and research infrastructure. Faculty and students can access federal funding through NSF, NIH, and other agencies.',
                    'source': 'sample_data'
                },
                {
                    'title': 'Grant Opportunities',
                    'content': 'Current grant opportunities include NSF research grants, NIH funding for health sciences, and internal MSU funding for interdisciplinary research. Contact the Office of Research and Innovation for assistance.',
                    'source': 'sample_data'
                }
            ]
        
        return documents
        
    except Exception as e:
        print(f"Error getting documents: {str(e)}")
        return []

def generate_bedrock_response(query, docs):
    """Generate regular (non-streaming) response using Bedrock"""
    try:
        # Build context from documents
        doc_context = "\n".join([
            f"Document: {doc['title']}\nContent: {doc['content']}\nSource: {doc['source']}\n"
            for doc in docs
        ])
        
        # Build MSU-specific prompt
        system_prompt = """You are the MSU Research Assistant, designed to help Michigan State University community members with research-related questions, grant opportunities, university policies, and connecting researchers with resources.

Always maintain a friendly, professional tone appropriate for the MSU community. If you don't have enough information to answer completely, suggest contacting MSU Research and Innovation office or other relevant MSU departments."""

        user_prompt = f"""Context from MSU knowledge base:
{doc_context}

User question: {query}

Please provide a helpful, accurate response based on the MSU-specific information provided."""

        # Use converse API for regular response
        response = bedrock.converse(
            modelId='anthropic.claude-3-haiku-20240307-v1:0',
            messages=[
                {
                    'role': 'user',
                    'content': [{'text': user_prompt}]
                }
            ],
            system=[{'text': system_prompt}],
            inferenceConfig={
                'maxTokens': 1000,
                'temperature': 0.1
            }
        )
        
        return response['output']['message']['content'][0]['text']
        
    except Exception as e:
        print(f"Bedrock error: {str(e)}")
        return f"I apologize, but I'm having trouble processing your request right now. Error: {str(e)}. Please try again later or contact MSU IT support."

def create_response(status_code, body):
    """Create standardized API response with CORS headers"""
    return {
        'statusCode': status_code,
        'headers': {
            'Content-Type': 'application/json',
            'Access-Control-Allow-Origin': '*',
            'Access-Control-Allow-Headers': 'Content-Type',
            'Access-Control-Allow-Methods': 'GET,POST,OPTIONS'
        },
        'body': json.dumps(body)
    }
