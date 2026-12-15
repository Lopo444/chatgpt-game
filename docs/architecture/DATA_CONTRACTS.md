# Data Contracts

JSON schemas live in `data/schemas/`. Contract versions are integers and are never changed in place after release. Unknown fields should be ignored where safe; missing required fields fail validation. IDs are stable snake_case strings. Paths use `res://` and must resolve during validation.
