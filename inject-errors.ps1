# inject-errors.ps1
# Script to inject intentional errors into app.py for SRE agent testing
# Usage: .\inject-errors.ps1 -ErrorType <type>
# Available error types: keyerror, typeerror, zerodiv, timeout, memory, import, syntax, connection, all, reset

param(
    [Parameter(Mandatory=$true)]
    [ValidateSet("keyerror", "typeerror", "zerodiv", "timeout", "memory", "import", "syntax", "connection", "all", "reset")]
    [string]$ErrorType
)

$AppFile = Join-Path $PSScriptRoot "app.py"
$BackupFile = Join-Path $PSScriptRoot "app.py.backup"

# Create backup if it doesn't exist
if (-not (Test-Path $BackupFile)) {
    Copy-Item $AppFile $BackupFile
    Write-Host "Created backup at $BackupFile" -ForegroundColor Green
}

function Reset-App {
    if (Test-Path $BackupFile) {
        Copy-Item $BackupFile $AppFile -Force
        Write-Host "App restored from backup" -ForegroundColor Green
    } else {
        Write-Host "No backup file found!" -ForegroundColor Red
    }
}

function Inject-KeyError {
    $content = Get-Content $AppFile -Raw
    
    # Add a route that triggers a KeyError
    $injection = @"

@app.route('/api/customer/<customer_id>/profile')
def get_customer_profile(customer_id):
    """INJECTED ERROR: KeyError - accessing non-existent dictionary key."""
    customer_data = {'name': 'John Doe', 'email': 'john@example.com'}
    # BUG: 'address' key doesn't exist
    return jsonify({'profile': customer_data['address']}), 200

"@
    
    $marker = "if __name__ == '__main__':"
    $content = $content -replace [regex]::Escape($marker), "$injection`n$marker"
    Set-Content $AppFile $content -NoNewline
    Write-Host "Injected KeyError bug in /api/customer/<id>/profile endpoint" -ForegroundColor Yellow
}

function Inject-TypeError {
    $content = Get-Content $AppFile -Raw
    
    $injection = @"

@app.route('/api/calculate-priority')
def calculate_priority():
    """INJECTED ERROR: TypeError - invalid type operation."""
    base_priority = request.args.get('priority', '5')  # Returns string
    # BUG: Trying to perform arithmetic on string without conversion
    calculated = base_priority + 10
    return jsonify({'calculated_priority': calculated}), 200

"@
    
    $marker = "if __name__ == '__main__':"
    $content = $content -replace [regex]::Escape($marker), "$injection`n$marker"
    Set-Content $AppFile $content -NoNewline
    Write-Host "Injected TypeError bug in /api/calculate-priority endpoint" -ForegroundColor Yellow
}

function Inject-ZeroDivision {
    $content = Get-Content $AppFile -Raw
    
    $injection = @"

@app.route('/api/tickets/stats')
def get_ticket_stats():
    """INJECTED ERROR: ZeroDivisionError."""
    total_tickets = len(tickets)
    closed_tickets = len([t for t in tickets.values() if t.get('status') == 'closed'])
    # BUG: Division by zero when no closed tickets
    avg_per_closed = total_tickets / closed_tickets
    return jsonify({'average_per_closed': avg_per_closed}), 200

"@
    
    $marker = "if __name__ == '__main__':"
    $content = $content -replace [regex]::Escape($marker), "$injection`n$marker"
    Set-Content $AppFile $content -NoNewline
    Write-Host "Injected ZeroDivisionError bug in /api/tickets/stats endpoint" -ForegroundColor Yellow
}

function Inject-Timeout {
    $content = Get-Content $AppFile -Raw
    
    # Add import if not present
    if ($content -notmatch "import time") {
        $content = $content -replace "import os", "import os`nimport time"
    }
    
    $injection = @"

@app.route('/api/long-operation')
def long_operation():
    """INJECTED ERROR: Simulated timeout/slow response."""
    # BUG: Blocking operation that causes timeout
    time.sleep(120)  # Sleep for 2 minutes
    return jsonify({'status': 'completed'}), 200

"@
    
    $marker = "if __name__ == '__main__':"
    $content = $content -replace [regex]::Escape($marker), "$injection`n$marker"
    Set-Content $AppFile $content -NoNewline
    Write-Host "Injected timeout bug in /api/long-operation endpoint" -ForegroundColor Yellow
}

function Inject-MemoryLeak {
    $content = Get-Content $AppFile -Raw
    
    $injection = @"

# INJECTED: Memory leak storage
_memory_leak_storage = []

@app.route('/api/process-data')
def process_data():
    """INJECTED ERROR: Memory leak - unbounded list growth."""
    # BUG: Appending large data without cleanup
    large_data = 'X' * 1000000  # 1MB string
    _memory_leak_storage.append(large_data)
    return jsonify({
        'status': 'processed',
        'memory_entries': len(_memory_leak_storage)
    }), 200

"@
    
    $marker = "if __name__ == '__main__':"
    $content = $content -replace [regex]::Escape($marker), "$injection`n$marker"
    Set-Content $AppFile $content -NoNewline
    Write-Host "Injected memory leak bug in /api/process-data endpoint" -ForegroundColor Yellow
}

function Inject-ImportError {
    $content = Get-Content $AppFile -Raw
    
    $injection = @"

@app.route('/api/analyze')
def analyze_data():
    """INJECTED ERROR: ImportError - missing module."""
    # BUG: Importing non-existent module
    import nonexistent_analytics_module
    result = nonexistent_analytics_module.analyze({'data': 'test'})
    return jsonify({'analysis': result}), 200

"@
    
    $marker = "if __name__ == '__main__':"
    $content = $content -replace [regex]::Escape($marker), "$injection`n$marker"
    Set-Content $AppFile $content -NoNewline
    Write-Host "Injected ImportError bug in /api/analyze endpoint" -ForegroundColor Yellow
}

function Inject-SyntaxError {
    $content = Get-Content $AppFile -Raw
    
    $injection = @"

@app.route('/api/broken')
def broken_endpoint()
    """INJECTED ERROR: SyntaxError - missing colon."""
    return jsonify({'status': 'ok'}), 200

"@
    
    $marker = "if __name__ == '__main__':"
    $content = $content -replace [regex]::Escape($marker), "$injection`n$marker"
    Set-Content $AppFile $content -NoNewline
    Write-Host "Injected SyntaxError bug (missing colon) - app will fail to start!" -ForegroundColor Red
}

function Inject-ConnectionError {
    $content = Get-Content $AppFile -Raw
    
    # Add import if not present
    if ($content -notmatch "import requests") {
        $content = "import requests`n" + $content
    }
    
    $injection = @"

@app.route('/api/external-service')
def call_external_service():
    """INJECTED ERROR: Connection error - unreachable host."""
    # BUG: Trying to connect to non-existent service without timeout/retry
    response = requests.get('http://nonexistent-service.local:9999/api/data', timeout=5)
    return jsonify({'external_data': response.json()}), 200

"@
    
    $marker = "if __name__ == '__main__':"
    $content = $content -replace [regex]::Escape($marker), "$injection`n$marker"
    Set-Content $AppFile $content -NoNewline
    Write-Host "Injected ConnectionError bug in /api/external-service endpoint" -ForegroundColor Yellow
}

# Main execution
switch ($ErrorType) {
    "keyerror"    { Inject-KeyError }
    "typeerror"   { Inject-TypeError }
    "zerodiv"     { Inject-ZeroDivision }
    "timeout"     { Inject-Timeout }
    "memory"      { Inject-MemoryLeak }
    "import"      { Inject-ImportError }
    "syntax"      { Inject-SyntaxError }
    "connection"  { Inject-ConnectionError }
    "all" {
        Inject-KeyError
        Inject-TypeError
        Inject-ZeroDivision
        Inject-Timeout
        Inject-MemoryLeak
        Inject-ImportError
        Inject-ConnectionError
        # Note: Syntax error excluded from 'all' as it breaks the app completely
    }
    "reset" { Reset-App }
}

Write-Host ""
Write-Host "Available error triggers:" -ForegroundColor Cyan
Write-Host "  keyerror    - GET /api/customer/<id>/profile"
Write-Host "  typeerror   - GET /api/calculate-priority?priority=5"
Write-Host "  zerodiv     - GET /api/tickets/stats"
Write-Host "  timeout     - GET /api/long-operation"
Write-Host "  memory      - GET /api/process-data (call multiple times)"
Write-Host "  import      - GET /api/analyze"
Write-Host "  syntax      - Breaks app startup"
Write-Host "  connection  - GET /api/external-service"
Write-Host ""
Write-Host "Use '.\inject-errors.ps1 -ErrorType reset' to restore original app" -ForegroundColor Cyan
