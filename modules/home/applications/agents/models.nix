# Models offered by pi and zaly, as provider/model ids.
{
  lib,
  claudeCode,
}: let
  quick =
    if claudeCode
    then "anthropic/claude-sonnet-5-6"
    else "azure/gpt-6-luna";
in {
  inherit quick;
  default =
    if claudeCode
    then "anthropic/claude-opus-5-6"
    else "azure/gpt-6.2-sol";
  enabled =
    ["azure/gpt-6.3-astra" "azure/gpt-6.2-sol"]
    ++ lib.optional claudeCode "anthropic/claude-opus-5-6"
    ++ [quick];
}
