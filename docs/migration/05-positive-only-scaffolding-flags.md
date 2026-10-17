# 05: Positive-only scaffolding flags

`mamba create` no longer accepts `--no-cli-maker`. Supply `--cli-maker` to
install the design skill without prompting, or omit it to use the confirmation
prompt (whose default answer is no). `--install` and `--git` remain affirmative
shortcuts for their respective prompts. For unattended creation, supply all
three affirmative flags.
