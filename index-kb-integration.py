import json
import boto3
import os
from datetime import datetime

# Initialize AWS clients
bedrock = boto3.client('bedrock-runtime', region_name=os.environ.get('BEDROCK_REGION', 'us-east-1'))
bedrock_agent = boto3.client('bedrock-agent-runtime', region_name=os.environ.get('BEDROCK_REGION', 'us-east-1'))
s3 = boto3.client('s3')

def lambda_handler(event, context):
    """Enhanced chat handler with Bedrock Knowledge Base integration"""
    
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
        
        # Query Knowledge Base for relevant context
        kb_context = query_knowledge_base(user_message)
        
        # Generate response using Bedrock
        if stream_requested:
            return generate_streaming_response(user_message, kb_context, context)
        else:
            response = generate_bedrock_response(user_message, kb_context)
            return create_response(200, {
                'response': response,
                'timestamp': datetime.now().isoformat(),
                'demo': True,
                'knowledge_base_used': True,
                'sources': kb_context.get('sources', [])
            })
        
    except Exception as e:
        print(f"Error: {str(e)}")
        return create_response(500, {'error': f'Internal server error: {str(e)}'})

def query_knowledge_base(query):
    """Query the Bedrock Knowledge Base for relevant context"""
    try:
        knowledge_base_id = os.environ.get('KNOWLEDGE_BASE_ID')
        
        if not knowledge_base_id:
            print("No Knowledge Base ID configured, falling back to S3 documents")
            return get_fallback_documents()
        
        print(f"Querying Knowledge Base: {knowledge_base_id}")
        
        # Query the knowledge base
        response = bedrock_agent.retrieve(
            knowledgeBaseId=knowledge_base_id,
            retrievalQuery={
                'text': query
            },
            retrievalConfiguration={
                'vectorSearchConfiguration': {
                    'numberOfResults': 5,
                    'overrideSearchType': 'HYBRID'  # Use both semantic and keyword search
                }
            }
        )
        
        # Extract relevant information from results
        context_docs = []
        sources = []
        
        for result in response.get('retrievalResults', []):
            content = result.get('content', {}).get('text', '')
            location = result.get('location', {})
            score = result.get('score', 0)
            
            # Extract source information
            source_info = {
                'uri': location.get('s3Location', {}).get('uri', 'Unknown'),
                'score': score
            }
            sources.append(source_info)
            
            # Add to context
            context_docs.append({
                'content': content,
                'source': source_info['uri'],
                'relevance_score': score
            })
        
        print(f"Retrieved {len(context_docs)} documents from Knowledge Base")
        
        return {
            'documents': context_docs,
            'sources': sources,
            'query': query
        }
        
    except Exception as e:
        print(f"Knowledge Base query error: {str(e)}")
        # Fallback to S3 documents if KB query fails
        return get_fallback_documents()

def get_fallback_documents():
    """Fallback to S3 documents if Knowledge Base is unavailable"""
    try:
        bucket_name = os.environ.get('DOCUMENTS_BUCKET')
        
        if not bucket_name:
            return get_default_msu_content()
        
        # List objects in bucket
        response = s3.list_objects_v2(Bucket=bucket_name, MaxKeys=5)
        
        documents = []
        sources = []
        
        for obj in response.get('Contents', []):
            try:
                # Get object content
                content_response = s3.get_object(Bucket=bucket_name, Key=obj['Key'])
                content = content_response['Body'].read().decode('utf-8')
                
                source_uri = f"s3://{bucket_name}/{obj['Key']}"
                
                documents.append({
                    'content': content[:2000],  # First 2000 chars
                    'source': source_uri,
                    'relevance_score': 0.8  # Default score for S3 fallback
                })
                
                sources.append({
                    'uri': source_uri,
                    'score': 0.8
                })
                
            except Exception as e:
                print(f"Error reading {obj['Key']}: {str(e)}")
                continue
        
        return {
            'documents': documents,
            'sources': sources,
            'query': 'fallback_s3'
        }
        
    except Exception as e:
        print(f"S3 fallback error: {str(e)}")
        return get_default_msu_content()

def get_default_msu_content():
    """Default MSU content when no other sources are available"""
    default_docs = [
        {
            'content': '''Michigan State University Research Support Services:

MSU provides comprehensive research support including:
- Grant opportunity identification and proposal development
- Research compliance and regulatory guidance  
- High-performance computing resources through HPCC
- Research data management and storage solutions
- Technology transfer and commercialization support
- Interdisciplinary research collaboration facilitation

Key research areas include agriculture, engineering, medicine, social sciences, and natural sciences.''',
            'source': 'default_msu_research_overview',
            'relevance_score': 0.7
        },
        {
            'content': '''MSU Grant and Funding Opportunities:

Available funding sources:
- Federal agencies: NSF, NIH, DOE, USDA, NASA
- Private foundations and industry partnerships
- Internal MSU funding programs
- State of Michigan research initiatives

The Office of Research and Innovation provides:
- Pre-award support and proposal development
- Post-award administration and compliance
- Research development workshops and training
- Strategic research planning assistance''',
            'source': 'default_msu_funding_info',
            'relevance_score': 0.7
        }
    ]
    
    return {
        'documents': default_docs,
        'sources': [{'uri': doc['source'], 'score': doc['relevance_score']} for doc in default_docs],
        'query': 'default_content'
    }

def generate_streaming_response(query, kb_context, lambda_context):
    """Generate streaming response using Bedrock converse_stream with KB context"""
    try:
        # Build context from KB results
        context_text = build_context_from_kb(kb_context)
        
        # Build MSU-specific prompt with KB context
        system_prompt = """You are the MSU Research Assistant, designed to help Michigan State University community members with research-related questions, grant opportunities, university policies, and connecting researchers with resources.

Use ONLY the provided context to answer questions. If the context doesn't contain relevant information about what the user is asking, say "I don't have specific information about that in my current knowledge base. I recommend contacting the MSU Office of Research and Innovation at (517) 355-2186 or visiting research.msu.edu for more detailed assistance."

Never make assumptions or provide information not explicitly stated in the context. Always maintain a friendly, professional tone appropriate for the MSU community.

When referencing information from the knowledge base, you can mention that the information comes from MSU's research resources, but don't explicitly mention "knowledge base" or technical details about the retrieval system."""

        user_prompt = f"""Based on the following MSU research information:

{context_text}

User question: {query}

Please provide a helpful, accurate response. If the provided information doesn't fully answer the question, suggest contacting the MSU Office of Research and Innovation or other relevant MSU departments for additional assistance."""

        # Use converse_stream for streaming response
        response = bedrock.converse_stream(
            modelId='anthropic.claude-3-5-sonnet-20240620-v1:0',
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
                    # Send completion signal with sources
                    end_data = {
                        'type': 'end',
                        'full_response': full_response,
                        'timestamp': datetime.now().isoformat(),
                        'demo': True,
                        'knowledge_base_used': True,
                        'sources': kb_context.get('sources', [])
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

def generate_bedrock_response(query, kb_context):
    """Generate regular (non-streaming) response using Bedrock with KB context"""
    try:
        # Build context from KB results
        context_text = build_context_from_kb(kb_context)
        
        # Build MSU-specific prompt with KB context
        system_prompt = """You are the MSU Research Assistant, designed to help Michigan State University community members with research-related questions, grant opportunities, university policies, and connecting researchers with resources.

Use ONLY the provided context to answer questions. If the context doesn't contain relevant information about what the user is asking, say "I don't have specific information about that in my current knowledge base. I recommend contacting the MSU Office of Research and Innovation at (517) 355-2186 or visiting research.msu.edu for more detailed assistance."

Never make assumptions or provide information not explicitly stated in the context. Always maintain a friendly, professional tone appropriate for the MSU community.

When referencing information from the knowledge base, you can mention that the information comes from MSU's research resources, but don't explicitly mention "knowledge base" or technical details about the retrieval system."""

        user_prompt = f"""Based on the following MSU research information:

{context_text}

User question: {query}

Please provide a helpful, accurate response. If the provided information doesn't fully answer the question, suggest contacting the MSU Office of Research and Innovation or other relevant MSU departments for additional assistance."""

        # Use converse API for regular response
        response = bedrock.converse(
            modelId='anthropic.claude-3-5-sonnet-20240620-v1:0',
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

def build_context_from_kb(kb_context):
    """Build formatted context string from Knowledge Base results"""
    if not kb_context or not kb_context.get('documents'):
        return "No specific MSU research information available for this query."
    
    context_parts = []
    for i, doc in enumerate(kb_context['documents'][:3], 1):  # Use top 3 results
        content = doc['content'][:1500]  # Limit content length
        source = doc.get('source', 'Unknown source')
        score = doc.get('relevance_score', 0)
        
        context_parts.append(f"""
Document {i} (Relevance: {score:.2f}):
{content}
Source: {source}
""")
    
    return "\n".join(context_parts)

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
