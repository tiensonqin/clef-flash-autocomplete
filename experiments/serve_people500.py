import argparse
import json
import re
from http.server import BaseHTTPRequestHandler, HTTPServer
from urllib.error import URLError

from people500 import MODEL, analyze, first_index


class Handler(BaseHTTPRequestHandler):
    model_name = MODEL

    def do_POST(self):
        if self.path != "/suggest":
            self.send_error(404)
            return
        try:
            payload = json.loads(self.rfile.read(int(self.headers["Content-Length"])))
            draft = payload["draft"]
            if not isinstance(draft, str):
                raise TypeError("Draft must be a string")
        except (KeyError, TypeError, ValueError):
            self.send_error(400, "Provide a JSON object with a draft string.")
            return
        try:
            answer = analyze(draft, self.model_name)
        except (URLError, TimeoutError):
            self.send_error(502, "The local Ollama service did not answer.")
            return
        words = re.findall(r"[a-z0-9]+(?:-[a-z0-9]+)*", draft.lower())
        first_matches = {index for word in words for index in first_index.get(word, ())}
        response = {
            "retrieval": answer["retrieval"],
            "sameGivenName": len(first_matches),
            "candidates": answer["candidates"],
            "modelScore": answer["model_score"],
            "selected": answer["suggestion"],
            "lookupMs": answer["lookup_ms"],
            "inferenceMs": answer["inference_ms"],
        }
        encoded = json.dumps(response, ensure_ascii=False).encode()
        self.send_response(200)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(encoded)))
        self.end_headers()
        self.wfile.write(encoded)


def main():
    parser = argparse.ArgumentParser(description="Serve the 500-person demo on localhost.")
    parser.add_argument("--model", default=MODEL, help="Name of the model in local Ollama")
    Handler.model_name = parser.parse_args().model
    with HTTPServer(("127.0.0.1", 11437), Handler) as server:
        try:
            server.serve_forever()
        except KeyboardInterrupt:
            pass


if __name__ == "__main__":
    main()
