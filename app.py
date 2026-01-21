from flask import Flask, request, jsonify, send_from_directory
from flask_swagger_ui import get_swaggerui_blueprint
from datetime import datetime
import uuid
import os
import sys
import logging
import traceback
import csv
from pathlib import Path

app = Flask(__name__)

# =============================================================================
# Logging Configuration - Writes to CSV for Self-Healing Agent
# =============================================================================

# Path to the log CSV file
LOG_CSV_PATH = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), 'logs', 'app_logs.csv')

def ensure_log_file_exists():
    """Create the log CSV file with headers if it doesn't exist."""
    log_dir = os.path.dirname(LOG_CSV_PATH)
    if log_dir and not os.path.exists(log_dir):
        os.makedirs(log_dir)
    
    if not os.path.exists(LOG_CSV_PATH):
        with open(LOG_CSV_PATH, 'w', newline='', encoding='utf-8') as f:
            writer = csv.writer(f)
            writer.writerow([
                'timestamp', 'level', 'message', 'source_file', 
                'line_number', 'stack_trace', 'raw_log'
            ])

def log_to_csv(level: str, message: str, source_file: str = None, 
               line_number: int = None, stack_trace: str = None):
    """Write a log entry to the CSV file."""
    ensure_log_file_exists()
    
    timestamp = datetime.utcnow().isoformat()
    raw_log = f"{timestamp} {level}: {message}"
    if stack_trace:
        raw_log += f"\n{stack_trace}"
    
    with open(LOG_CSV_PATH, 'a', newline='', encoding='utf-8') as f:
        writer = csv.writer(f)
        writer.writerow([
            timestamp,
            level,
            message,
            source_file or '',
            line_number or '',
            stack_trace or '',
            raw_log
        ])

# Configure Flask's built-in logger
logging.basicConfig(level=logging.INFO)
logger = logging.getLogger(__name__)


# =============================================================================
# Error Handlers - Capture exceptions and log to CSV
# =============================================================================

@app.errorhandler(Exception)
def handle_exception(e):
    """Handle all unhandled exceptions and log them to CSV."""
    # Get traceback info
    exc_type, exc_value, exc_tb = sys.exc_info()
    tb_lines = traceback.format_exception(exc_type, exc_value, exc_tb)
    stack_trace = ''.join(tb_lines)
    
    # Extract file and line number from traceback
    source_file = None
    line_number = None
    if exc_tb:
        source_file = exc_tb.tb_frame.f_code.co_filename
        line_number = exc_tb.tb_lineno
    
    # Log to CSV for self-healing agent
    log_to_csv(
        level='ERROR',
        message=f"{exc_type.__name__}: {str(e)}",
        source_file=source_file,
        line_number=line_number,
        stack_trace=stack_trace
    )
    
    # Also log to console
    logger.error(f"Unhandled exception: {e}", exc_info=True)
    
    # Return error response
    return jsonify({
        'error': 'Internal server error',
        'message': str(e)
    }), 500


@app.errorhandler(404)
def handle_not_found(e):
    """Handle 404 errors."""
    log_to_csv(level='WARNING', message=f"404 Not Found: {request.url}")
    return jsonify({'error': 'Resource not found'}), 404


@app.errorhandler(400)
def handle_bad_request(e):
    """Handle 400 errors."""
    log_to_csv(level='WARNING', message=f"400 Bad Request: {request.url} - {str(e)}")
    return jsonify({'error': 'Bad request', 'message': str(e)}), 400


@app.before_request
def log_request():
    """Log incoming requests."""
    log_to_csv(
        level='INFO',
        message=f"Request: {request.method} {request.path}"
    )

# Swagger UI configuration
SWAGGER_URL = '/api/docs'
API_URL = '/openapi.json'

swaggerui_blueprint = get_swaggerui_blueprint(
    SWAGGER_URL,
    API_URL,
    config={
        'app_name': "Contoso Customer Support API"
    }
)

app.register_blueprint(swaggerui_blueprint, url_prefix=SWAGGER_URL)

# In-memory storage for support tickets
tickets = {}


@app.route('/')
def home():
    """Home route with API information."""
    return jsonify({
        'name': 'Contoso Customer Support API',
        'version': '1.0.0',
        'endpoints': {
            'tickets': '/tickets',
            'openapi_spec': '/openapi.json'
        }
    }), 200


@app.route('/openapi.json')
def serve_openapi_spec():
    """Serve the OpenAPI specification file."""
    return send_from_directory(os.path.dirname(os.path.abspath(__file__)), 'openapi.json')


@app.route('/tickets', methods=['POST'])
def add_ticket():
    """Add a new support ticket."""
    data = request.get_json()
    
    if not data:
        return jsonify({'error': 'Request body is required'}), 400
    
    # Validate required fields
    required_fields = ['customer_name', 'subject', 'description']
    missing_fields = [field for field in required_fields if field not in data]
    
    if missing_fields:
        return jsonify({'error': f'Missing required fields: {", ".join(missing_fields)}'}), 400
    
    # Create ticket
    ticket_id = str(uuid.uuid4())
    ticket = {
        'id': ticket_id,
        'customer_name': data['customer_name'],
        'subject': data['subject'],
        'description': data['description'],
        'status': 'open',
        'priority': data.get('priority', 'medium'),
        'created_at': datetime.utcnow().isoformat(),
        'updated_at': datetime.utcnow().isoformat()
    }
    
    tickets[ticket_id] = ticket
    
    return jsonify({'message': 'Ticket created successfully', 'ticket': ticket}), 201


@app.route('/tickets', methods=['GET'])
def get_tickets():
    """Get all support tickets."""
    return jsonify({'tickets': list(tickets.values())}), 200


@app.route('/tickets/<ticket_id>', methods=['GET'])
def get_ticket(ticket_id):
    """Get a specific support ticket by ID."""
    ticket = tickets.get(ticket_id)
    
    if not ticket:
        return jsonify({'error': 'Ticket not found'}), 404
    
    return jsonify({'ticket': ticket}), 200


@app.route('/tickets/<ticket_id>/summary', methods=['GET'])
def get_ticket_summary(ticket_id):
    """Get a summary of a specific ticket - BUG: accesses non-existent key."""
    ticket = tickets.get(ticket_id)
    
    if not ticket:
        return jsonify({'error': 'Ticket not found'}), 404
    
    # BUG: 'assigned_to' key doesn't exist in the ticket dictionary
    summary = f"Ticket {ticket['id']} - {ticket['subject']} - Assigned to: {ticket['assigned_to']}"
    
    return jsonify({'summary': summary}), 200


if __name__ == '__main__':
    app.run(debug=True, host='0.0.0.0', port=8080)
