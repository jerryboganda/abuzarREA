"""A stand-in for the vendor's FiscalizationApp listener, for testing the program's fiscalization path without FBR.

usage: python -I mock_fiscal_listener.py <port> <answer>    answer: 1 (fiscalized), 0 (failed), or empty (send nothing, close)
Listens on all addresses, prints each request (`S<code>` / `R<code>`) with the time, answers once per connection.
Use a test port (the test database copies point the program at 59999); never the real listener's port 9111.
"""
import socket, sys, datetime


def main(port, answer):
    if port == 9111:
        raise SystemExit('refusing: 9111 is the real listener')
    srv = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
    srv.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    srv.bind(('0.0.0.0', port))
    srv.listen(5)
    print('listening on', port, 'answering', repr(answer), flush=True)
    while True:
        c, a = srv.accept()
        try:
            data = c.recv(256)
            print(datetime.datetime.now().strftime('%H:%M:%S'), 'request', repr(data.decode('latin-1')), flush=True)
            if answer:
                c.sendall(answer.encode('latin-1'))
        finally:
            c.close()


if __name__ == '__main__':
    main(int(sys.argv[1]), sys.argv[2] if len(sys.argv) > 2 else '')
