#!/bin/bash

# MSU Research Assistant - Demo Deployment Script with AWS Profile
# Simplified version for quick demonstrations

set -e

# Configuration
STACK_NAME="msu-research-demo"
AWS_REGION="us-east-1"
AWS_PROFILE="shajohs-admin"  # Your SSO profile

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

print_status() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

print_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Function to check AWS CLI
check_aws_cli() {
    print_status "Checking AWS CLI configuration with profile: $AWS_PROFILE"
    
    if ! command -v aws &> /dev/null; then
        print_error "AWS CLI is not installed. Please install it first."
        exit 1
    fi
    
    if ! aws sts get-caller-identity --profile $AWS_PROFILE &> /dev/null; then
        print_error "AWS CLI profile '$AWS_PROFILE' is not working. Please check your SSO login."
        print_status "Try running: aws sso login --profile $AWS_PROFILE"
        exit 1
    fi
    
    print_success "AWS CLI is configured with profile: $AWS_PROFILE"
}

# Function to check Bedrock access
check_bedrock_access() {
    print_status "Checking Bedrock model access..."
    
    # Check if Claude 3.5 Sonnet is available
    if aws bedrock list-foundation-models --region $AWS_REGION --profile $AWS_PROFILE --query 'modelSummaries[?contains(modelId, `anthropic.claude-3-5-sonnet`)]' --output text | grep -q "anthropic.claude-3-5-sonnet"; then
        print_success "Claude 3.5 Sonnet is available"
    else
        print_warning "Claude 3.5 Sonnet may not be available. You may need to request model access in the AWS Console."
        print_warning "Go to AWS Console > Bedrock > Model Access and request access to Claude 3.5 Sonnet"
    fi
}

# Function to deploy the demo stack
deploy_demo() {
    print_status "Deploying MSU Research Assistant Demo..."
    
    # Check if stack exists
    if aws cloudformation describe-stacks --stack-name $STACK_NAME --region $AWS_REGION --profile $AWS_PROFILE &> /dev/null; then
        print_status "Stack exists, updating..."
        aws cloudformation update-stack \
            --stack-name $STACK_NAME \
            --template-body file://./msu-research-assistant-demo.yaml \
            --parameters ParameterKey=BedrockRegion,ParameterValue=$AWS_REGION \
            --capabilities CAPABILITY_NAMED_IAM \
            --region $AWS_REGION \
            --profile $AWS_PROFILE
        
        print_status "Waiting for stack update to complete..."
        aws cloudformation wait stack-update-complete \
            --stack-name $STACK_NAME \
            --region $AWS_REGION \
            --profile $AWS_PROFILE
    else
        print_status "Creating new stack..."
        aws cloudformation create-stack \
            --stack-name $STACK_NAME \
            --template-body file://./msu-research-assistant-demo.yaml \
            --parameters ParameterKey=BedrockRegion,ParameterValue=$AWS_REGION \
            --capabilities CAPABILITY_NAMED_IAM \
            --region $AWS_REGION \
            --profile $AWS_PROFILE
        
        print_status "Waiting for stack creation to complete..."
        aws cloudformation wait stack-create-complete \
            --stack-name $STACK_NAME \
            --region $AWS_REGION \
            --profile $AWS_PROFILE
    fi
    
    print_success "Demo stack deployed successfully!"
}

# Function to upload sample documents
upload_sample_docs() {
    print_status "Uploading sample documents..."
    
    # Get bucket name from stack outputs
    BUCKET_NAME=$(aws cloudformation describe-stacks \
        --stack-name $STACK_NAME \
        --region $AWS_REGION \
        --profile $AWS_PROFILE \
        --query 'Stacks[0].Outputs[?OutputKey==`DocumentsBucket`].OutputValue' \
        --output text)
    
    # Create sample documents
    mkdir -p sample-docs
    
    cat > sample-docs/msu-research-policies.txt << 'EOF'
Michigan State University Research Policies and Procedures

MSU is committed to supporting world-class research across all disciplines. Our research enterprise includes:

1. Grant Opportunities:
   - Federal funding through NSF, NIH, DOE, and other agencies
   - State and foundation grants
   - Internal MSU funding programs
   - Industry partnerships and collaborations

2. Research Support Services:
   - Office of Research and Innovation (ORI)
   - Research compliance and ethics oversight
   - Technology transfer and commercialization
   - Research computing and data services

3. Facilities and Infrastructure:
   - State-of-the-art laboratories and equipment
   - High-performance computing resources
   - Specialized research centers and institutes
   - Animal and plant research facilities

4. Compliance Requirements:
   - IRB approval for human subjects research
   - IACUC oversight for animal research
   - Biosafety and chemical safety protocols
   - Export control and data security measures

For more information, contact the Office of Research and Innovation at ori@msu.edu or visit research.msu.edu.
EOF

    cat > sample-docs/grant-opportunities.txt << 'EOF'
Current Grant Opportunities at Michigan State University

Federal Funding Opportunities:
- NSF Research Grants: Basic research across all scientific disciplines
- NIH Funding: Health and biomedical research
- DOE Grants: Energy and environmental research
- USDA Funding: Agricultural and food science research
- NASA Grants: Space and earth science research

Foundation and Private Funding:
- Gates Foundation: Global health and development
- Ford Foundation: Social justice and inequality
- Kellogg Foundation: Families and communities
- Corporate partnerships with industry leaders

Internal MSU Funding:
- Faculty Excellence Grants: Up to $50,000 for innovative research
- Interdisciplinary Research Grants: Cross-college collaborations
- Graduate Student Research Grants: Support for thesis research
- Undergraduate Research Opportunities Program (UROP)

Application Process:
1. Identify funding opportunities through Pivot database
2. Contact program officers for guidance
3. Develop proposal with ORI support
4. Submit through MSU's electronic research administration system
5. Comply with all university and sponsor requirements

For assistance with grant applications, contact:
- Pre-award Services: preaward@msu.edu
- Post-award Services: postaward@msu.edu
- Research Development: researchdev@msu.edu
EOF

    cat > sample-docs/research-computing.txt << 'EOF'
MSU Research Computing Services

High-Performance Computing (HPC):
- HPCC (High Performance Computing Center)
- GPU clusters for machine learning and AI research
- Large memory systems for big data analysis
- Specialized software and applications

Data Services:
- Research data storage and backup
- Data management planning assistance
- Secure data handling for sensitive research
- Data visualization and analysis tools

Cloud Computing:
- AWS research credits and support
- Microsoft Azure for Education
- Google Cloud Platform access
- Hybrid cloud solutions

Support Services:
- Research computing consultations
- Training workshops and tutorials
- Software installation and optimization
- Troubleshooting and technical support

Getting Started:
1. Request an HPCC account at hpcc.msu.edu
2. Attend orientation and training sessions
3. Work with consultants to optimize your workflows
4. Access 24/7 support for critical research needs

Contact Information:
- HPCC Help: help@hpcc.msu.edu
- Research Computing: researchcomputing@msu.edu
- Phone: (517) 432-6200
EOF

    # Upload sample documents to S3
    aws s3 cp sample-docs/ s3://$BUCKET_NAME/ --recursive --profile $AWS_PROFILE
    
    print_success "Sample documents uploaded to S3 bucket: $BUCKET_NAME"
    
    # Clean up local files
    rm -rf sample-docs
}

# Function to test the deployment
test_deployment() {
    print_status "Testing the deployment..."
    
    # Get API endpoint from stack outputs
    API_ENDPOINT=$(aws cloudformation describe-stacks \
        --stack-name $STACK_NAME \
        --region $AWS_REGION \
        --profile $AWS_PROFILE \
        --query 'Stacks[0].Outputs[?OutputKey==`ChatEndpoint`].OutputValue' \
        --output text)
    
    HEALTH_ENDPOINT=$(aws cloudformation describe-stacks \
        --stack-name $STACK_NAME \
        --region $AWS_REGION \
        --profile $AWS_PROFILE \
        --query 'Stacks[0].Outputs[?OutputKey==`HealthEndpoint`].OutputValue' \
        --output text)
    
    # Test health endpoint
    print_status "Testing health endpoint..."
    if curl -s "$HEALTH_ENDPOINT" | grep -q "healthy"; then
        print_success "Health check passed"
    else
        print_warning "Health check may have issues"
    fi
    
    # Test chat endpoint
    print_status "Testing chat endpoint..."
    RESPONSE=$(curl -s -X POST "$API_ENDPOINT" \
        -H "Content-Type: application/json" \
        -d '{"message": "What grant opportunities are available at MSU?"}')
    
    if echo "$RESPONSE" | grep -q "response"; then
        print_success "Chat endpoint is working"
        echo "Sample response: $(echo "$RESPONSE" | jq -r '.response' | head -c 100)..."
    else
        print_warning "Chat endpoint may have issues"
        echo "Response: $RESPONSE"
    fi
}

# Function to display deployment info
show_deployment_info() {
    print_success "Deployment completed successfully!"
    echo ""
    echo "=== DEMO DEPLOYMENT SUMMARY ==="
    
    API_ENDPOINT=$(aws cloudformation describe-stacks \
        --stack-name $STACK_NAME \
        --region $AWS_REGION \
        --profile $AWS_PROFILE \
        --query 'Stacks[0].Outputs[?OutputKey==`APIEndpoint`].OutputValue' \
        --output text)
    
    CHAT_ENDPOINT=$(aws cloudformation describe-stacks \
        --stack-name $STACK_NAME \
        --region $AWS_REGION \
        --profile $AWS_PROFILE \
        --query 'Stacks[0].Outputs[?OutputKey==`ChatEndpoint`].OutputValue' \
        --output text)
    
    HEALTH_ENDPOINT=$(aws cloudformation describe-stacks \
        --stack-name $STACK_NAME \
        --region $AWS_REGION \
        --profile $AWS_PROFILE \
        --query 'Stacks[0].Outputs[?OutputKey==`HealthEndpoint`].OutputValue' \
        --output text)
    
    BUCKET_NAME=$(aws cloudformation describe-stacks \
        --stack-name $STACK_NAME \
        --region $AWS_REGION \
        --profile $AWS_PROFILE \
        --query 'Stacks[0].Outputs[?OutputKey==`DocumentsBucket`].OutputValue' \
        --output text)
    
    echo "AWS Profile: $AWS_PROFILE"
    echo "API Base URL: $API_ENDPOINT"
    echo "Chat Endpoint: $CHAT_ENDPOINT"
    echo "Health Check: $HEALTH_ENDPOINT"
    echo "Documents Bucket: $BUCKET_NAME"
    echo ""
    echo "=== TESTING COMMANDS ==="
    echo "Health Check:"
    echo "curl $HEALTH_ENDPOINT"
    echo ""
    echo "Chat Test:"
    echo "curl -X POST $CHAT_ENDPOINT \\"
    echo "  -H 'Content-Type: application/json' \\"
    echo "  -d '{\"message\": \"What research support does MSU provide?\"}'"
    echo ""
    echo "=== FRONTEND DEMO ==="
    echo "1. Open demo-frontend.html in your browser"
    echo "2. Enter this Chat Endpoint URL: $CHAT_ENDPOINT"
    echo "3. Start chatting with the MSU Research Assistant!"
    echo ""
    echo "=== ESTIMATED DEMO COSTS ==="
    echo "Lambda: ~\$0.01-0.10 per demo session"
    echo "API Gateway: ~\$0.01 per 1000 requests"
    echo "S3: ~\$0.01 per month for sample documents"
    echo "Bedrock: ~\$0.01-0.05 per conversation"
    echo "Total: <\$1 per day for typical demo usage"
}

# Function to cleanup demo
cleanup_demo() {
    print_status "Cleaning up demo deployment..."
    
    # Get bucket name before deleting stack
    BUCKET_NAME=$(aws cloudformation describe-stacks \
        --stack-name $STACK_NAME \
        --region $AWS_REGION \
        --profile $AWS_PROFILE \
        --query 'Stacks[0].Outputs[?OutputKey==`DocumentsBucket`].OutputValue' \
        --output text 2>/dev/null || echo "")
    
    # Empty S3 bucket if it exists
    if [ ! -z "$BUCKET_NAME" ]; then
        print_status "Emptying S3 bucket: $BUCKET_NAME"
        aws s3 rm s3://$BUCKET_NAME --recursive --profile $AWS_PROFILE 2>/dev/null || true
    fi
    
    # Delete CloudFormation stack
    if aws cloudformation describe-stacks --stack-name $STACK_NAME --region $AWS_REGION --profile $AWS_PROFILE &> /dev/null; then
        print_status "Deleting CloudFormation stack..."
        aws cloudformation delete-stack \
            --stack-name $STACK_NAME \
            --region $AWS_REGION \
            --profile $AWS_PROFILE
        
        print_status "Waiting for stack deletion to complete..."
        aws cloudformation wait stack-delete-complete \
            --stack-name $STACK_NAME \
            --region $AWS_REGION \
            --profile $AWS_PROFILE
        
        print_success "Demo cleanup completed"
    else
        print_warning "Stack $STACK_NAME does not exist"
    fi
}

# Main function
main() {
    print_status "MSU Research Assistant - Demo Deployment"
    print_status "Stack: $STACK_NAME"
    print_status "Region: $AWS_REGION"
    print_status "Profile: $AWS_PROFILE"
    echo ""
    
    check_aws_cli
    check_bedrock_access
    deploy_demo
    upload_sample_docs
    
    # Wait a moment for everything to be ready
    sleep 10
    
    test_deployment
    show_deployment_info
}

# Parse command line arguments
case "${1:-deploy}" in
    deploy)
        main
        ;;
    test)
        test_deployment
        ;;
    info)
        show_deployment_info
        ;;
    cleanup)
        cleanup_demo
        ;;
    *)
        echo "Usage: $0 [deploy|test|info|cleanup]"
        echo "  deploy  - Deploy the demo (default)"
        echo "  test    - Test the deployed endpoints"
        echo "  info    - Show deployment information"
        echo "  cleanup - Delete all demo resources"
        exit 1
        ;;
esac
