# Knowledge Base Integration Guide

This guide walks you through connecting your MSU Research Assistant demo to the Bedrock Knowledge Base (ID: O1ZKBWUG0M).

## 🚀 Quick Deployment

### 1. Deploy the Enhanced Demo

```bash
cd /Users/shajohs/Q-DEMOS/Research-Assistant/scripts/
./deploy-kb-demo.sh deploy
```

This will:
- Create a new CloudFormation stack with KB integration
- Deploy Lambda function with Knowledge Base access
- Set up API Gateway with enhanced endpoints
- Configure proper IAM permissions

### 2. Update Frontend

After deployment, update your frontend:

1. **Get the new API endpoint** from the deployment output
2. **Open** `frontend/demo-frontend-kb.html`
3. **Update** the `API_ENDPOINT` variable with your new URL
4. **Test** the enhanced semantic search capabilities

### 3. Test Knowledge Base Integration

Try these enhanced queries that showcase semantic understanding:

- "What research computing resources are available?" (finds HPC info)
- "How can I get help with grant applications?" (finds support services)
- "Tell me about MSU cloud services" (finds cloud computing info)
- "What research centers focus on sustainability?" (finds relevant centers)

## 🔧 Technical Details

### Knowledge Base Configuration

- **Knowledge Base ID**: `O1ZKBWUG0M`
- **Vector Database**: OpenSearch Serverless
- **Embedding Model**: Amazon Titan Embeddings G1 - Text
- **Search Type**: Hybrid (semantic + keyword)
- **Results per Query**: Top 5 most relevant documents

### Lambda Function Enhancements

The new Lambda function (`index-kb-integration.py`) includes:

- **Knowledge Base querying** via `bedrock-agent-runtime`
- **Semantic search** with relevance scoring
- **Source attribution** in responses
- **Fallback handling** if KB is unavailable
- **Enhanced context building** from retrieved documents

### API Response Format

Enhanced responses now include:

```json
{
  "response": "AI-generated response text",
  "timestamp": "2024-07-24T02:00:00Z",
  "demo": true,
  "knowledge_base_used": true,
  "sources": [
    {
      "uri": "s3://bucket/document.txt",
      "score": 0.85
    }
  ]
}
```

## 📊 Monitoring and Debugging

### CloudWatch Logs

Monitor these log groups:
- `/aws/lambda/msu-demo-chat-kb-handler` - Lambda execution logs
- Look for "Knowledge Base query" messages to verify KB integration

### Testing Knowledge Base Directly

You can test the KB directly via AWS CLI:

```bash
aws bedrock-agent-runtime retrieve \
  --knowledge-base-id O1ZKBWUG0M \
  --retrieval-query '{"text":"MSU research computing"}' \
  --region us-east-1
```

### Common Issues

1. **"Knowledge Base not found"**
   - Verify KB ID is correct
   - Check region (should be us-east-1)
   - Ensure proper IAM permissions

2. **"No results from Knowledge Base"**
   - Check if KB has been synced/ingested
   - Try broader search terms
   - Verify documents are in the data source

3. **Lambda timeout errors**
   - KB queries can take 5-10 seconds
   - Current timeout is 60 seconds (should be sufficient)

## 🔄 Rollback Plan

If you need to rollback to the basic demo:

```bash
# Cleanup KB demo
./deploy-kb-demo.sh cleanup

# Redeploy basic demo
./deploy-demo-with-profile.sh deploy
```

## 📈 Performance Optimization

### Cost Optimization
- KB queries cost ~$0.0001 per query
- OpenSearch Serverless scales automatically
- Consider caching frequent queries in production

### Response Time Optimization
- KB queries add 2-5 seconds to response time
- Consider implementing async processing for production
- Use streaming responses for better UX

## 🎯 Demo Talking Points

When demonstrating the KB integration:

1. **Semantic Understanding**: "Notice how it understands 'computing resources' and finds HPC information"
2. **Source Attribution**: "Each response shows which documents were used"
3. **Relevance Scoring**: "The system ranks sources by relevance"
4. **Fallback Handling**: "If the KB is unavailable, it gracefully falls back"
5. **Cost Efficiency**: "Vector search adds minimal cost while providing much better results"

## 🔧 Customization Options

### Adding More Content
1. Upload new documents to the KB's S3 data source
2. Trigger KB sync in the Bedrock console
3. New content becomes immediately searchable

### Adjusting Search Parameters
Edit the Lambda function to modify:
- Number of results returned (currently 5)
- Search type (HYBRID, SEMANTIC, or KEYWORD)
- Relevance score thresholds

### Enhanced UI Features
The new frontend includes:
- Source attribution display
- Relevance score indicators
- KB connection status
- Enhanced sample questions

---

**Your Knowledge Base integration is now ready! The demo showcases semantic search capabilities that go far beyond simple keyword matching.** 🧠✨
