# Clef-Flash Autocomplete Lab

A native macOS prototype that uses local Clef-Flash inference to suggest existing pages, tags, and objects from ordinary editor text. Suggestions can be applied or ignored. Background analysis continues during typing and preserves later edits when applying a suggestion to earlier text. The app ships with a synthetic catalog of 36 entries.

## Run on macOS

The Swift packages target macOS 26 or later and require Swift 6.2 or later. Start Ollama in one terminal with `ollama serve`, then run these commands in another terminal from the repository root.

```sh
ollama pull clef-flash
ollama create clef-flash-editor -f Modelfile
./build-app.sh
open AutocompleteLab.app
```

`clef-flash-editor` uses the same weights with a 2,048-token context. The main app can fall back to `clef-flash` if the editor profile is unavailable. Both clients use the local Ollama System One endpoint.

## Run the editor checks and benchmarks

```sh
swift run -c release AutocompleteLab --check
swift run -c release AutocompleteLab --benchmark
swift run -c release AutocompleteLab --validation
```

The benchmark commands write JSON to standard output. They use the included synthetic catalog and evaluate both suggestions and abstentions.

## Run the 500-person experiment

```sh
python3 experiments/people500.py > people500-results.json
```

The experiment generates 500 synthetic people and runs 42 examples. It retrieves candidates using names, aliases, team terms, and project identifiers before asking Clef. A single candidate gets a yes/no question. Multiple candidates get a choice question with an abstain option. The report includes case-level outcomes, candidate recall, precision among shown suggestions, and warm inference timings.

To open the separate 500-person editor, start its local retrieval service in one terminal and run its Swift package in another.

```sh
python3 experiments/serve_people500.py
```

```sh
swift run -c release --package-path experiments/People500
```
