# Renders merged settings JSON as settings.luau in the layout OmniWM writes
# itself (sorted keys, 4-space indent, trailing commas), so a GUI save after a
# Nix merge produces a small diff.

def reserved:
  IN("and", "break", "continue", "do", "else", "elseif", "end", "false",
     "for", "function", "if", "in", "local", "nil", "not", "or", "repeat",
     "return", "then", "true", "until", "while");

# JSON escapes are valid Luau escapes except \uXXXX, which Luau spells \u{XXXX}.
# The lookbehind skips a literal backslash followed by "u".
def luau_string:
  tojson
  | gsub("(?<prefix>(?<!\\\\)(?:\\\\\\\\)*)\\\\u(?<hex>[0-9a-fA-F]{4})";
         "\(.prefix)\\u{\(.hex)}");

def luau_key:
  if test("^[A-Za-z_][A-Za-z0-9_]*$") and (reserved | not)
  then .
  else "[\(luau_string)]"
  end;

def render($indent):
  ($indent + "    ") as $inner
  | if type == "object" then
      if length == 0 then "{}"
      else
        "{\n"
        + ([to_entries | sort_by(.key)[]
            | "\($inner)\(.key | luau_key) = \(.value | render($inner)),\n"]
           | add)
        + "\($indent)}"
      end
    elif type == "array" then
      if length == 0 then "{}"
      else "{\n" + (map("\($inner)\(render($inner)),\n") | add) + "\($indent)}"
      end
    elif type == "string" then luau_string
    elif type == "number" or type == "boolean" then tostring
    else error("cannot render \(type) as Luau")
    end;

"--!strict\nlocal settings: OmniWMSettings = \(render(""))\nreturn settings"
