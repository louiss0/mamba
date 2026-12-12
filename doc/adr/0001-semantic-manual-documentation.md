# Semantic manual documentation with macro-language adapters

Mamba manual-page generation will use a target-independent semantic documentation model rather than emitting traditional `man(7)` or `mdoc(7)` syntax directly from command metadata. Applications author lightweight prose plus typed documentation metadata; adapters lower that semantic representation to a concrete manual macro language. Traditional `man(7)` is the first adapter because it offers the simplest end-to-end implementation and mature Pandoc validation, while `mdoc(7)` remains a planned adapter because its CLI-specific semantics closely match Mamba's registry.

Raw roff fragments are deliberately unsupported. They would make generated content opaque to validation, alternate renderers, and custom formatters. Tables and arbitrary typesetting are deferred rather than encoded as target-specific escape hatches.
