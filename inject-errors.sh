#!/bin/bash
# inject-errors.sh
# Script to inject intentional errors into app.py for SRE agent testing
# Usage: ./inject-errors.sh <error_type>
# Available error types: keyerror, typeerror, zerodiv, timeout, memory, import, syntax, connection, all, reset

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APP_FILE="$SCRIPT_DIR/app.py"
BACKUP_FILE="$SCRIPT_DIR/app.py.backup"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

# Create backup if it doesn't exist
create_backup() {
    if [ ! -f "$BACKUP_FILE" ]; then
        cp "$APP_FILE" "$BACKUP_FILE"
        echo -e "${GREEN}Created backup at $BACKUP_FILE${NC}"
    fi
}

reset_app() {
    if [ -f "$BACKUP_FILE" ]; then
        cp "$BACKUP_FILE" "$APP_FILE"
        echo -e "${GREEN}App restored from backup${NC}"
    else
        echo -e "${RED}No backup file found!${NC}"
    fi
}

inject_keyerror() {
    create_backup
    
    cat >> "$APP_FILE" << 'INJECTION'

@app.route('/api/customer/<customer_id>/profile')
def get_customer_profile(customer_id):
    """INJECTED ERROR: KeyError - accessing non-existent dictionary key."""
    customer_data = {'name': 'John Doe', 'email': 'john@example.com'}
    # BUG: 'address' key doesn't exist
    return jsonify({'profile': customer_data['address']}), 200
INJECTION

    # Move the injection before if __name__
    sed -i '/^@app.route.*customer.*profile/,/return jsonify.*address.*200$/{H;d}; /if __name__/{x;G}' "$APP_FILE" 2>/dev/null || true
    
    echo -e "${YELLOW}Injected KeyError bug in /api/customer/<id>/profile endpoint${NC}"
}

inject_typeerror() {
    create_backup
    
    # Insert before if __name__
    sed -i "/if __name__ == '__main__':/i\\
\\
@app.route('/api/calculate-priority')\\
def calculate_priority():\\
    \"\"\"INJECTED ERROR: TypeError - invalid type operation.\"\"\"\\
    base_priority = request.args.get('priority', '5')  # Returns string\\
    # BUG: Trying to perform arithmetic on string without conversion\\
    calculated = base_priority + 10\\
    return jsonify({'calculated_priority': calculated}), 200\\
" "$APP_FILE"
    
    echo -e "${YELLOW}Injected TypeError bug in /api/calculate-priority endpoint${NC}"
}

inject_zerodiv() {
    create_backup
    
    sed -i "/if __name__ == '__main__':/i\\
\\
@app.route('/api/tickets/stats')\\
def get_ticket_stats():\\
    \"\"\"INJECTED ERROR: ZeroDivisionError.\"\"\"\\
    total_tickets = len(tickets)\\
    closed_tickets = len([t for t in tickets.values() if t.get('status') == 'closed'])\\
    # BUG: Division by zero when no closed tickets\\
    avg_per_closed = total_tickets / closed_tickets\\
    return jsonify({'average_per_closed': avg_per_closed}), 200\\
" "$APP_FILE"
    
    echo -e "${YELLOW}Injected ZeroDivisionError bug in /api/tickets/stats endpoint${NC}"
}

inject_timeout() {
    create_backup
    
    # Add import time if not present
    if ! grep -q "import time" "$APP_FILE"; then
        sed -i '/import os/a import time' "$APP_FILE"
    fi
    
    sed -i "/if __name__ == '__main__':/i\\
\\
@app.route('/api/long-operation')\\
def long_operation():\\
    \"\"\"INJECTED ERROR: Simulated timeout/slow response.\"\"\"\\
    # BUG: Blocking operation that causes timeout\\
    time.sleep(120)  # Sleep for 2 minutes\\
    return jsonify({'status': 'completed'}), 200\\
" "$APP_FILE"
    
    echo -e "${YELLOW}Injected timeout bug in /api/long-operation endpoint${NC}"
}

inject_memory() {
    create_backup
    
    sed -i "/if __name__ == '__main__':/i\\
\\
# INJECTED: Memory leak storage\\
_memory_leak_storage = []\\
\\
@app.route('/api/process-data')\\
def process_data():\\
    \"\"\"INJECTED ERROR: Memory leak - unbounded list growth.\"\"\"\\
    # BUG: Appending large data without cleanup\\
    large_data = 'X' * 1000000  # 1MB string\\
    _memory_leak_storage.append(large_data)\\
    return jsonify({\\
        'status': 'processed',\\
        'memory_entries': len(_memory_leak_storage)\\
    }), 200\\
" "$APP_FILE"
    
    echo -e "${YELLOW}Injected memory leak bug in /api/process-data endpoint${NC}"
}

inject_import() {
    create_backup
    
    sed -i "/if __name__ == '__main__':/i\\
\\
@app.route('/api/analyze')\\
def analyze_data():\\
    \"\"\"INJECTED ERROR: ImportError - missing module.\"\"\"\\
    # BUG: Importing non-existent module\\
    import nonexistent_analytics_module\\
    result = nonexistent_analytics_module.analyze({'data': 'test'})\\
    return jsonify({'analysis': result}), 200\\
" "$APP_FILE"
    
    echo -e "${YELLOW}Injected ImportError bug in /api/analyze endpoint${NC}"
}

inject_syntax() {
    create_backup
    
    sed -i "/if __name__ == '__main__':/i\\
\\
@app.route('/api/broken')\\
def broken_endpoint()\\
    \"\"\"INJECTED ERROR: SyntaxError - missing colon.\"\"\"\\
    return jsonify({'status': 'ok'}), 200\\
" "$APP_FILE"
    
    echo -e "${RED}Injected SyntaxError bug (missing colon) - app will fail to start!${NC}"
}

inject_connection() {
    create_backup
    
    # Add import requests if not present
    if ! grep -q "import requests" "$APP_FILE"; then
        sed -i '1i import requests' "$APP_FILE"
    fi
    
    sed -i "/if __name__ == '__main__':/i\\
\\
@app.route('/api/external-service')\\
def call_external_service():\\
    \"\"\"INJECTED ERROR: Connection error - unreachable host.\"\"\"\\
    # BUG: Trying to connect to non-existent service without timeout/retry\\
    response = requests.get('http://nonexistent-service.local:9999/api/data', timeout=5)\\
    return jsonify({'external_data': response.json()}), 200\\
" "$APP_FILE"
    
    echo -e "${YELLOW}Injected ConnectionError bug in /api/external-service endpoint${NC}"
}

inject_all() {
    inject_keyerror
    inject_typeerror
    inject_zerodiv
    inject_timeout
    inject_memory
    inject_import
    inject_connection
    # Note: Syntax error excluded from 'all' as it breaks the app completely
}

show_help() {
    echo -e "${CYAN}Usage: $0 <error_type>${NC}"
    echo ""
    echo "Available error types:"
    echo "  keyerror    - Inject KeyError (GET /api/customer/<id>/profile)"
    echo "  typeerror   - Inject TypeError (GET /api/calculate-priority?priority=5)"
    echo "  zerodiv     - Inject ZeroDivisionError (GET /api/tickets/stats)"
    echo "  timeout     - Inject timeout/slow response (GET /api/long-operation)"
    echo "  memory      - Inject memory leak (GET /api/process-data)"
    echo "  import      - Inject ImportError (GET /api/analyze)"
    echo "  syntax      - Inject SyntaxError (breaks app startup)"
    echo "  connection  - Inject ConnectionError (GET /api/external-service)"
    echo "  all         - Inject all errors except syntax"
    echo "  reset       - Restore original app from backup"
    echo ""
}

# Main execution
case "$1" in
    keyerror)   inject_keyerror ;;
    typeerror)  inject_typeerror ;;
    zerodiv)    inject_zerodiv ;;
    timeout)    inject_timeout ;;
    memory)     inject_memory ;;
    import)     inject_import ;;
    syntax)     inject_syntax ;;
    connection) inject_connection ;;
    all)        inject_all ;;
    reset)      reset_app ;;
    *)          show_help; exit 1 ;;
esac

echo ""
echo -e "${CYAN}Available error triggers:${NC}"
echo "  keyerror    - GET /api/customer/<id>/profile"
echo "  typeerror   - GET /api/calculate-priority?priority=5"
echo "  zerodiv     - GET /api/tickets/stats"
echo "  timeout     - GET /api/long-operation"
echo "  memory      - GET /api/process-data (call multiple times)"
echo "  import      - GET /api/analyze"
echo "  syntax      - Breaks app startup"
echo "  connection  - GET /api/external-service"
echo ""
echo -e "${CYAN}Use '$0 reset' to restore original app${NC}"
