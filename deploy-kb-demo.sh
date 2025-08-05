#!/bin/bash

# MSU Research Assistant - Knowledge Base Demo Deployment Script
# This script deploys the enhanced demo with Bedrock Knowledge Base integration

set -e

# Configuration
STACK_NAME="msu-research-assistant-kb-demo"
TEMPLATE_FILE="./msu-research-assistant-kb-demo.yaml"
REGION="us-east-1"
KNOWLEDGE_BASE_ID="O1ZKBWUG0M"  # Your specific KB ID
AWS_PROFILE="shajohs-admin"  # AWS profile to use

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Function to print colored output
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

# Function to check if AWS CLI is configured
check_aws_cli() {
    if ! command -v aws &> /dev/null; then
        print_error "AWS CLI is not installed. Please install it first."
        exit 1
    fi
    
    if ! aws sts get-caller-identity --profile $AWS_PROFILE &> /dev/null; then
        print_error "AWS CLI is not configured for profile $AWS_PROFILE. Please run 'aws sso login --profile $AWS_PROFILE' first."
        exit 1
    fi
    
    print_success "AWS CLI is configured for profile $AWS_PROFILE"
}

# Function to check Bedrock model access
check_bedrock_access() {
    print_status "Checking Bedrock model access..."
    
    if aws bedrock list-foundation-models --region $REGION --profile $AWS_PROFILE &> /dev/null; then
        print_success "Bedrock access confirmed"
    else
        print_warning "Cannot verify Bedrock access. Make sure you have enabled Claude 3 Haiku model access in the Bedrock console."
    fi
}

# Function to verify Knowledge Base exists
check_knowledge_base() {
    print_status "Verifying Knowledge Base access..."
    
    if aws bedrock-agent get-knowledge-base --knowledge-base-id $KNOWLEDGE_BASE_ID --region $REGION --profile $AWS_PROFILE &> /dev/null; then
        print_success "Knowledge Base $KNOWLEDGE_BASE_ID is accessible"
    else
        print_error "Cannot access Knowledge Base $KNOWLEDGE_BASE_ID. Please verify:"
        echo "  1. Knowledge Base ID is correct"
        echo "  2. Knowledge Base exists in region $REGION"
        echo "  3. You have proper permissions"
        exit 1
    fi
}

# Function to deploy CloudFormation stack
deploy_stack() {
    print_status "Deploying CloudFormation stack: $STACK_NAME"
    
    # Check if stack exists
    if aws cloudformation describe-stacks --stack-name $STACK_NAME --region $REGION &> /dev/null; then
        print_status "Stack exists, updating..."
        aws cloudformation update-stack \
            --stack-name $STACK_NAME \
            --template-body file://$TEMPLATE_FILE \
            --parameters ParameterKey=KnowledgeBaseId,ParameterValue=$KNOWLEDGE_BASE_ID \
            --capabilities CAPABILITY_NAMED_IAM \
            --region $REGION \
            --profile $AWS_PROFILE
        
        print_status "Waiting for stack update to complete..."
        aws cloudformation wait stack-update-complete --stack-name $STACK_NAME --region $REGION --profile $AWS_PROFILE
    else
        print_status "Creating new stack..."
        aws cloudformation create-stack \
            --stack-name $STACK_NAME \
            --template-body file://$TEMPLATE_FILE \
            --parameters ParameterKey=KnowledgeBaseId,ParameterValue=$KNOWLEDGE_BASE_ID \
            --capabilities CAPABILITY_NAMED_IAM \
            --region $REGION \
            --profile $AWS_PROFILE
        
        print_status "Waiting for stack creation to complete..."
        aws cloudformation wait stack-create-complete --stack-name $STACK_NAME --region $REGION --profile $AWS_PROFILE
    fi
    
    print_success "Stack deployment completed successfully!"
}

# Function to get stack outputs
get_outputs() {
    print_status "Retrieving stack outputs..."
    
    OUTPUTS=$(aws cloudformation describe-stacks \
        --stack-name $STACK_NAME \
        --region $REGION \
        --query 'Stacks[0].Outputs' \
        --output table)
    
    echo "$OUTPUTS"
    
    # Get specific endpoints
    API_ENDPOINT=$(aws cloudformation describe-stacks \
        --stack-name $STACK_NAME \
        --region $REGION \
        --query 'Stacks[0].Outputs[?OutputKey==`ChatEndpoint`].OutputValue' \
        --output text)
    
    HEALTH_ENDPOINT=$(aws cloudformation describe-stacks \
        --stack-name $STACK_NAME \
        --region $REGION \
        --query 'Stacks[0].Outputs[?OutputKey==`HealthEndpoint`].OutputValue' \
        --output text)
    
    echo ""
    print_success "🚀 Demo is ready!"
    echo ""
    echo "📋 Quick Test Commands:"
    echo "  Health Check: curl $HEALTH_ENDPOINT"
    echo "  Chat Test:    curl -X POST $API_ENDPOINT -H 'Content-Type: application/json' -d '{\"message\":\"What research support does MSU offer?\"}'"
    echo ""
    echo "🌐 Frontend Integration:"
    echo "  Update your frontend to use: $API_ENDPOINT"
    echo ""
    echo "🔍 Knowledge Base Integration:"
    echo "  Knowledge Base ID: $KNOWLEDGE_BASE_ID"
    echo "  Enhanced with semantic search capabilities"
}

# Function to test the deployment
test_deployment() {
    print_status "Testing deployment..."
    
    # Test health endpoint
    if curl -s $HEALTH_ENDPOINT | grep -q "healthy"; then
        print_success "Health check passed"
    else
        print_warning "Health check failed - but deployment may still be working"
    fi
    
    # Test chat endpoint with sample question
    print_status "Testing chat functionality..."
    RESPONSE=$(curl -s -X POST $API_ENDPOINT \
        -H 'Content-Type: application/json' \
        -d '{"message":"What cloud services does MSU offer?"}')
    
    if echo "$RESPONSE" | grep -q "response"; then
        print_success "Chat functionality is working"
        echo "Sample response preview:"
        echo "$RESPONSE" | jq -r '.response' | head -3
        echo "..."
    else
        print_warning "Chat test may have failed. Check Lambda logs for details."
    fi
}

# Function to cleanup deployment
cleanup_stack() {
    print_status "Cleaning up CloudFormation stack: $STACK_NAME"
    
    aws cloudformation delete-stack --stack-name $STACK_NAME --region $REGION
    
    print_status "Waiting for stack deletion to complete..."
    aws cloudformation wait stack-delete-complete --stack-name $STACK_NAME --region $REGION
    
    print_success "Stack cleanup completed!"
}

# Main execution
case "${1:-deploy}" in
    "deploy")
        echo "🚀 MSU Research Assistant - Knowledge Base Demo Deployment"
        echo "=================================================="
        echo ""
        
        check_aws_cli
        check_bedrock_access
        check_knowledge_base
        deploy_stack
        get_outputs
        test_deployment
        
        echo ""
        print_success "✅ Deployment completed successfully!"
        echo ""
        echo "📖 Next Steps:"
        echo "  1. Update your frontend with the new API endpoint"
        echo "  2. Test with MSU-specific research questions"
        echo "  3. Monitor Lambda logs in CloudWatch for debugging"
        echo ""
        echo "🧹 To cleanup: $0 cleanup"
        ;;
    
    "cleanup")
        echo "🧹 Cleaning up MSU Research Assistant KB Demo"
        echo "============================================="
        cleanup_stack
        ;;
    
    "test")
        echo "🧪 Testing MSU Research Assistant KB Demo"
        echo "========================================"
        get_outputs
        test_deployment
        ;;
    
    "status")
        echo "📊 MSU Research Assistant KB Demo Status"
        echo "======================================="
        
        if aws cloudformation describe-stacks --stack-name $STACK_NAME --region $REGION &> /dev/null; then
            STATUS=$(aws cloudformation describe-stacks \
                --stack-name $STACK_NAME \
                --region $REGION \
                --query 'Stacks[0].StackStatus' \
                --output text)
            print_status "Stack Status: $STATUS"
            get_outputs
        else
            print_warning "Stack $STACK_NAME not found"
        fi
        ;;
    
    *)
        echo "Usage: $0 {deploy|cleanup|test|status}"
        echo ""
        echo "Commands:"
        echo "  deploy  - Deploy the Knowledge Base demo (default)"
        echo "  cleanup - Remove all resources"
        echo "  test    - Test the deployed demo"
        echo "  status  - Check deployment status"
        exit 1
        ;;
esac
