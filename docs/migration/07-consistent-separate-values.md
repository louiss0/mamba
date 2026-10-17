# Consistent separate option values (07)

Standalone short and long options accept `--output value`, `-o value`, and equals-attached forms. A value-taking option at the end of a short bundle now also accepts separate supply: `-tco value` is equivalent to `-t -c -o value`. Compact `-ovalue` supply and options before the final bundle member remain invalid.

An unrecognized dash-leading token is now a separate value, including `--unknown` or `-whatever`; normal declaration validation still applies. Applicable named inputs, recognizable short bundles, built-in help/version controls, and bare `--` are protected. To supply one of those literally, use `--output=--help` or `-o=--help`. Equals splitting occurs only at the first equals sign and empty inline string values remain valid.

Token ownership is structural, not selected by regex, numeric conversion, or value validity. Negative numeric values continue to work unless their spelling is itself a recognized applicable input.
