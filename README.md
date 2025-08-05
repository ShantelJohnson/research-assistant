# MSU Research Assistant - Quick Demo

This directory contains the quick demo version of the MSU Research Assistant with all frontend demo files.

## Files Included

### Frontend
- `demo-frontend-kb.html` - **Latest working version** - Self-contained HTML file with knowledge base integration
  - Features knowledge base integration
  - MSU-themed styling
  - Sample questions for quick testing
  - Configurable API endpoint
- `demo-frontend-streaming.html` - Streaming version with real-time response effects

### Backend
- `index-streaming.py` - AWS Lambda function for handling streaming chat requests
- `index-kb-integration.py` - **Enhanced Lambda function** with advanced KB integration
  - More comprehensive KB integration features
  - Enhanced error handling and logging
  - Integrates with AWS Bedrock for AI responses
  - Handles CORS for web frontend

### Infrastructure
- `msu-research-assistant-demo.yaml` - CloudFormation template for basic demo
- `msu-research-assistant-kb-demo.yaml` - CloudFormation template for KB-integrated demo (latest)

### Deployment Scripts
- `deploy-demo.sh` - Deployment script for basic demo
- `deploy-kb-demo.sh` - Deployment script for KB-integrated demo (recommended)
- `deploy-demo-with-profile.sh` - Demo deployment with AWS profile support

## Features

- **Knowledge Base Integration**: Latest version includes KB integration (demo-frontend-kb.html)
- **Streaming Responses**: Real-time typing effect for AI responses (demo-frontend-streaming.html)
- **MSU Branding**: University-themed interface and colors
- **Sample Questions**: Pre-configured questions for easy testing
- **Responsive Design**: Works on desktop and mobile devices
- **Error Handling**: Graceful error handling and user feedback

## Usage

**Quick Deployment (Recommended):**
1. Run `./deploy-kb-demo.sh` to deploy the latest KB-integrated version
2. The script will deploy the CloudFormation stack and provide the API endpoint
3. Update the API endpoint in `demo-frontend-kb.html` if needed
4. Open the HTML file in a web browser

**Manual Deployment:**
1. Deploy using CloudFormation template: `msu-research-assistant-kb-demo.yaml`
2. Configure API Gateway to point to the Lambda function
3. Update the API endpoint in `demo-frontend-kb.html` (recommended latest version)
4. Open the HTML file in a web browser

**Alternative:** Use `deploy-demo.sh` and `demo-frontend-streaming.html` for the basic streaming version.

## Configuration

The frontend expects an API Gateway endpoint that accepts POST requests with the following format:
```json
{
  "message": "User's question here"
}
```

And returns responses in the format:
```json
{
  "response": "AI assistant's response here"
}
```

## Notes

This is the quick demo version designed for rapid demonstrations and testing. The `demo-frontend-kb.html` file is the latest working version with knowledge base integration. For production use, consider the full implementation with additional features like enhanced security, monitoring, and advanced knowledge base features.
