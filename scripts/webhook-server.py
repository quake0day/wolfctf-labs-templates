#!/usr/bin/env python3

"""
Webhook Server for GitHub Deployment
Receives GitHub webhooks and triggers deployment
"""

import os
import hmac
import hashlib
import subprocess
import json
from flask import Flask, request, jsonify
from datetime import datetime
import logging

app = Flask(__name__)

# Configuration
WEBHOOK_SECRET = os.environ.get('WEBHOOK_SECRET', 'your-webhook-secret')
DEPLOY_SCRIPT = '/opt/wolverine/scripts/deploy.sh'
ALLOWED_BRANCHES = ['main', 'production']
LOG_FILE = '/var/log/wolverine-deploy.log'

# Setup logging
logging.basicConfig(
    level=logging.INFO,
    format='%(asctime)s - %(name)s - %(levelname)s - %(message)s',
    handlers=[
        logging.FileHandler(LOG_FILE),
        logging.StreamHandler()
    ]
)
logger = logging.getLogger(__name__)

def verify_signature(payload, signature):
    """Verify GitHub webhook signature"""
    if not signature:
        return False
    
    sha_name, signature = signature.split('=')
    if sha_name != 'sha256':
        return False
    
    mac = hmac.new(
        WEBHOOK_SECRET.encode(),
        msg=payload,
        digestmod=hashlib.sha256
    )
    
    return hmac.compare_digest(mac.hexdigest(), signature)

def run_deployment():
    """Execute deployment script"""
    try:
        logger.info("Starting deployment...")
        
        # Run deployment script
        result = subprocess.run(
            ['sudo', DEPLOY_SCRIPT, 'deploy'],
            capture_output=True,
            text=True,
            timeout=600  # 10 minutes timeout
        )
        
        if result.returncode == 0:
            logger.info("Deployment successful")
            logger.info(result.stdout)
            return True, result.stdout
        else:
            logger.error(f"Deployment failed with code {result.returncode}")
            logger.error(result.stderr)
            return False, result.stderr
            
    except subprocess.TimeoutExpired:
        logger.error("Deployment timed out")
        return False, "Deployment timed out after 10 minutes"
    except Exception as e:
        logger.error(f"Deployment error: {str(e)}")
        return False, str(e)

@app.route('/webhook', methods=['POST'])
def handle_webhook():
    """Handle GitHub webhook"""
    
    # Verify signature
    signature = request.headers.get('X-Hub-Signature-256')
    if not verify_signature(request.data, signature):
        logger.warning("Invalid webhook signature")
        return jsonify({'error': 'Invalid signature'}), 401
    
    # Parse payload
    try:
        payload = json.loads(request.data)
    except json.JSONDecodeError:
        return jsonify({'error': 'Invalid JSON'}), 400
    
    # Check event type
    event = request.headers.get('X-GitHub-Event')
    if event != 'push':
        logger.info(f"Ignoring event type: {event}")
        return jsonify({'message': f'Event {event} ignored'}), 200
    
    # Check branch
    branch = payload.get('ref', '').replace('refs/heads/', '')
    if branch not in ALLOWED_BRANCHES:
        logger.info(f"Ignoring push to branch: {branch}")
        return jsonify({'message': f'Branch {branch} not configured for deployment'}), 200
    
    # Get commit info
    commit = payload.get('head_commit', {})
    commit_id = commit.get('id', 'unknown')[:7]
    commit_message = commit.get('message', 'No message')
    commit_author = commit.get('author', {}).get('name', 'Unknown')
    
    logger.info(f"Deployment triggered by push to {branch}")
    logger.info(f"Commit: {commit_id} by {commit_author}")
    logger.info(f"Message: {commit_message}")
    
    # Run deployment in background (for immediate response)
    import threading
    
    def deploy_async():
        success, output = run_deployment()
        if success:
            logger.info(f"Deployment of {commit_id} completed successfully")
        else:
            logger.error(f"Deployment of {commit_id} failed")
    
    thread = threading.Thread(target=deploy_async)
    thread.daemon = True
    thread.start()
    
    return jsonify({
        'message': 'Deployment started',
        'branch': branch,
        'commit': commit_id,
        'author': commit_author
    }), 202

@app.route('/health', methods=['GET'])
def health_check():
    """Health check endpoint"""
    return jsonify({'status': 'healthy'}), 200

@app.route('/deploy/status', methods=['GET'])
def deployment_status():
    """Get last deployment status"""
    try:
        # Read last lines from log file
        with open(LOG_FILE, 'r') as f:
            lines = f.readlines()
            last_deploy = None
            
            for line in reversed(lines):
                if 'Deployment successful' in line or 'Deployment failed' in line:
                    last_deploy = line.strip()
                    break
            
            return jsonify({
                'last_deployment': last_deploy or 'No recent deployment'
            }), 200
    except Exception as e:
        return jsonify({'error': str(e)}), 500

if __name__ == '__main__':
    # For production, use gunicorn or uwsgi
    # Example: gunicorn -w 2 -b 0.0.0.0:5000 webhook-server:app
    app.run(host='0.0.0.0', port=5000, debug=False)