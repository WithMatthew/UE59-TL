"""Minimal stdlib MCP client for the Unreal Editor MCP server (Streamable HTTP, JSON responses).

Usage:
  python -I scripts/mcp_call.py --port 8111 list_toolsets
  python -I scripts/mcp_call.py --port 8111 describe_toolsets '{"toolset_names": ["X"]}'
  python -I scripts/mcp_call.py --port 8111 call_tool '{"toolset_name": "T", "tool_name": "t", "arguments": {}}'

Prints the tool's text content in full (the engine's mcp_smoke.py truncates it).
No progressToken is sent, so the server answers with a single application/json body.
"""

import argparse
import json
import sys
import urllib.request

PROTOCOL = '2025-11-25'


def post(url, body, session=None, timeout=600):
    headers = {'Content-Type': 'application/json', 'Accept': 'application/json, text/event-stream'}
    if session:
        headers['Mcp-Session-Id'] = session
        headers['Mcp-Protocol-Version'] = PROTOCOL
    req = urllib.request.Request(url, data=json.dumps(body).encode('utf-8'), headers=headers, method='POST')
    with urllib.request.urlopen(req, timeout=timeout) as resp:
        raw = resp.read().decode('utf-8')
        sid = resp.headers.get('Mcp-Session-Id')
        ctype = resp.headers.get('Content-Type', '')
    if not raw:
        return None, sid
    if 'text/event-stream' in ctype:  # take the last JSON-RPC message in the stream
        data = [line[5:].strip() for line in raw.splitlines() if line.startswith('data:')]
        raw = data[-1] if data else '{}'
    return json.loads(raw), sid


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--port', type=int, default=8111)
    ap.add_argument('--path', default='/mcp')
    ap.add_argument('--raw', action='store_true', help='print the full JSON-RPC result')
    ap.add_argument('tool')
    ap.add_argument('arguments', nargs='?', default='{}')
    a = ap.parse_args()
    url = f'http://127.0.0.1:{a.port}{a.path}'

    init, sid = post(url, {'jsonrpc': '2.0', 'id': 1, 'method': 'initialize', 'params': {
        'protocolVersion': PROTOCOL, 'capabilities': {}, 'clientInfo': {'name': 'ue59-learning', 'version': '0.1'}}})
    if not sid:
        sys.exit(f'no session id; initialize returned {init}')
    post(url, {'jsonrpc': '2.0', 'method': 'notifications/initialized'}, sid)
    try:
        res, _ = post(url, {'jsonrpc': '2.0', 'id': 2, 'method': 'tools/call',
                            'params': {'name': a.tool, 'arguments': json.loads(a.arguments)}}, sid)
    finally:
        req = urllib.request.Request(url, headers={'Mcp-Session-Id': sid}, method='DELETE')
        try:
            urllib.request.urlopen(req, timeout=10).close()
        except Exception:  # pylint: disable=broad-except
            pass

    if 'error' in res:
        print(json.dumps(res['error'], indent=1, ensure_ascii=False))
        sys.exit(2)
    result = res['result']
    if a.raw:
        print(json.dumps(result, indent=1, ensure_ascii=False))
    else:
        for block in result.get('content', []):
            print(block.get('text', json.dumps(block, ensure_ascii=False)))
        if 'structuredContent' in result:
            print(json.dumps(result['structuredContent'], indent=1, ensure_ascii=False))
    sys.exit(1 if result.get('isError') else 0)


if __name__ == '__main__':
    main()
