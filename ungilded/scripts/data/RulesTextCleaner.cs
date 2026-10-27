using System;
using System.Collections.Generic;
using System.Globalization;
using System.Linq;
using System.Net;
using System.Text;
using System.Text.RegularExpressions;

namespace Ungilded.Data;

/// <summary>
/// Turns Foundry pack description text into plain rulebook paragraphs: HTML tags go, links keep their
/// names, inline rolls and templates become words, and roll formulas are worked out at the cast rank.
/// </summary>
public static partial class RulesTextCleaner
{
    /// <summary>Strings that must not survive cleaning. The spell coverage spike checks for them.</summary>
    public static readonly string[] Leftovers = ["@", "[[", "]]", "<p", "</", "|", "{", "}"];

    public static string Clean(string? text, int rank)
    {
        if (string.IsNullOrWhiteSpace(text)) return "";
        string s = text.Replace("\r", "");
        s = Html(s);
        s = RollButtonLine().Replace(s, "");
        s = LabelledLink().Replace(s, "$1");
        s = EffectLink().Replace(s, "");
        s = NamedLink().Replace(s, m => m.Groups[1].Value);
        s = WrappedRoll().Replace(s, "$1");
        s = InlineRoll().Replace(s, m => Formula(m.Groups[1].Value, rank) is { } value ? value : m.Groups[1].Value);
        s = FlattenedRoll().Replace(s, "$1");
        s = InlineDamage(s, rank);
        s = TemplateArea().Replace(s, m => $"{m.Groups[2].Value}-foot {m.Groups[1].Value}");
        s = InlineCheck().Replace(s, Check);
        s = DegreeGlue().Replace(s, "\n");
        return Paragraphs(s);
    }

    private static string Html(string s)
    {
        s = BlockBreak().Replace(s, "\n");
        s = Tag().Replace(s, "");
        return WebUtility.HtmlDecode(s).Replace(' ', ' ');
    }

    private static string Paragraphs(string s)
    {
        var lines = s.Split('\n').Select(line => Spaces().Replace(line, " ").Trim()).ToList();
        var output = new StringBuilder();
        bool blank = false;
        foreach (var line in lines)
        {
            if (line.Length == 0) { blank = output.Length > 0; continue; }
            if (output.Length > 0) output.Append(blank ? "\n\n" : "\n");
            output.Append(line);
            blank = false;
        }
        return output.ToString();
    }

    private static string Check(Match m)
    {
        string kind = m.Groups[1].Value;
        var parts = m.Groups[2].Value.Split('|');
        string? dc = parts.Select(p => p.StartsWith("dc:", StringComparison.Ordinal) ? p[3..] : null).FirstOrDefault(p => p != null);
        string name = kind == "flat" ? "flat" : char.ToUpperInvariant(kind[0]) + kind[1..];
        bool checkFollows = m.Groups[3].Success;
        string noun = checkFollows || kind is "fortitude" or "reflex" or "will" ? "" : " check";
        return (dc != null ? $"DC {dc} {name}" : name) + noun + (checkFollows ? m.Groups[3].Value : "");
    }

    /// <summary>Each "formula[types]" becomes "dice types", the formula worked out at the rank.</summary>
    private static string InlineDamage(string s, int rank)
    {
        var output = new StringBuilder();
        int last = 0;
        foreach (Match m in DamageTypes().Matches(s))
        {
            int start = ExpressionStart(s, m.Index);
            if (start < last || start == m.Index) continue;
            string expression = s[start..m.Index];
            if (!expression.Any(char.IsDigit) && !expression.Contains("@item", StringComparison.Ordinal)) continue;
            string types = string.Join(" ", m.Groups[1].Value.Split('|')[0].Split(','));
            output.Append(s, last, start - last);
            output.Append(Formula(expression, rank) ?? expression).Append(' ').Append(types);
            last = m.Index + m.Length;
            int label = last < s.Length && s[last] == '{' ? s.IndexOf('}', last) : -1;
            if (label > 0) last = label + 1;
        }
        output.Append(s, last, s.Length - last);
        return output.ToString();
    }

    private static int ExpressionStart(string s, int bracket)
    {
        int depth = 0, i = bracket - 1;
        for (; i >= 0; i--)
        {
            char c = s[i];
            if (c == ')') depth++;
            else if (c == '(') { if (depth == 0) break; depth--; }
            else if (c == ' ' && depth > 0) continue;
            else if (!(char.IsLetterOrDigit(c) || c is '@' or '.' or '+' or '-' or '*' or '/')) break;
        }
        return i + 1;
    }

    /// <summary>"(1+floor((@item.rank-1)/2))d4" at rank 3 gives "2d4". Null when the formula has a
    /// part this reader does not know.</summary>
    public static string? Formula(string expression, int rank)
    {
        string e = expression.Trim();
        var dice = DiceFormula().Match(e);
        try
        {
            if (!dice.Success) return Number(new Expression(e, rank).Parse());
            string count = Number(new Expression(dice.Groups[1].Value, rank).Parse());
            string modifier = dice.Groups[3].Success ? dice.Groups[3].Value : "";
            return $"{count}d{dice.Groups[2].Value}{modifier}";
        }
        catch (FormatException) { return null; }
    }

    private static string Number(double value) => Math.Round(value).ToString(CultureInfo.InvariantCulture);

    /// <summary>Recursive descent over + - * /, parentheses, numbers, @item.rank, @item.level,
    /// floor, ceil, max and min.</summary>
    private sealed class Expression(string text, int rank)
    {
        private int _at;

        public double Parse()
        {
            double value = Sum();
            Skip();
            if (_at != text.Length) throw new FormatException(text);
            return value;
        }

        private double Sum()
        {
            double value = Product();
            while (true)
            {
                Skip();
                if (Eat('+')) value += Product();
                else if (Eat('-')) value -= Product();
                else return value;
            }
        }

        private double Product()
        {
            double value = Unary();
            while (true)
            {
                Skip();
                if (Eat('*')) value *= Unary();
                else if (Eat('/')) value /= Unary();
                else return value;
            }
        }

        private double Unary()
        {
            Skip();
            if (Eat('-')) return -Unary();
            if (Eat('('))
            {
                double inner = Sum();
                Skip();
                if (!Eat(')')) throw new FormatException(text);
                return inner;
            }
            if (_at < text.Length && char.IsDigit(text[_at]))
            {
                int start = _at;
                while (_at < text.Length && (char.IsDigit(text[_at]) || text[_at] == '.')) _at++;
                return double.Parse(text[start.._at], CultureInfo.InvariantCulture);
            }
            int wordStart = _at;
            while (_at < text.Length && (char.IsLetter(text[_at]) || text[_at] is '@' or '.')) _at++;
            string word = text[wordStart.._at];
            if (word is "@item.rank" or "@item.level") return rank;
            var args = new List<double>();
            Skip();
            if (!Eat('(')) throw new FormatException(text);
            do args.Add(Sum()); while (Eat(','));
            Skip();
            if (!Eat(')')) throw new FormatException(text);
            return word switch
            {
                "floor" => Math.Floor(args[0]),
                "ceil" => Math.Ceiling(args[0]),
                "max" => args.Max(),
                "min" => args.Min(),
                _ => throw new FormatException(text),
            };
        }

        private void Skip() { while (_at < text.Length && text[_at] == ' ') _at++; }
        private bool Eat(char c)
        {
            if (_at < text.Length && text[_at] == c) { _at++; return true; }
            return false;
        }
    }

    [GeneratedRegex(@"<\s*(?:br|hr)\s*/?\s*>|</\s*(?:p|li|h\d|div|tr)\s*>", RegexOptions.IgnoreCase)]
    private static partial Regex BlockBreak();
    [GeneratedRegex(@"<[^>]+>")]
    private static partial Regex Tag();
    [GeneratedRegex(@"(?m)^[ \t]*[^\s\[\]]+\[[a-z,]+(?:\|[^\]]*)?\]\{[^}\n]*\}[ \t]*$")]
    private static partial Regex RollButtonLine();
    [GeneratedRegex(@"@\w+\[(?:[^\[\]]|\[[^\]]*\])*\]\{([^}]*)\}")]
    private static partial Regex LabelledLink();
    [GeneratedRegex(@"@UUID\[[^\]]*Spell Effect:[^\]]*\]")]
    private static partial Regex EffectLink();
    [GeneratedRegex(@"@UUID\[[^\]]*?([^.\]]+)\]")]
    private static partial Regex NamedLink();
    [GeneratedRegex(@"@(?:Damage|Check|Template|Localize)\[((?:[^\[\]]|\[[^\]]*\])*)\]")]
    private static partial Regex WrappedRoll();
    [GeneratedRegex(@"\[\[/\w+ ([^\]#]*?)\s*(?:#[^\]]*)?\]\](?:\{[^}]*\})?")]
    private static partial Regex InlineRoll();
    /// <summary>A roll whose brackets were already stripped: "1d4 #rounds{1d4 rounds}".</summary>
    [GeneratedRegex(@"\S+ #[\w-]*\{([^}]*)\}")]
    private static partial Regex FlattenedRoll();
    [GeneratedRegex(@"\[([a-z]+(?:,[a-z]+)*(?:\|[^\]\s]*)?)\]")]
    private static partial Regex DamageTypes();
    [GeneratedRegex(@"(?:type:)?\b(burst|cone|emanation|line|cube|square)\|(?:[a-z]+:[^|\s,.;)]*\|)*?distance:(\d+)(?:\|[^\s,.;)]*)?")]
    private static partial Regex TemplateArea();
    [GeneratedRegex(@"(?:type:)?\b([a-z]+)\|([^\s,.;)]*)( check)?")]
    private static partial Regex InlineCheck();
    [GeneratedRegex(@"(?<=[.!?)\]])(?=(?:Critical Success|Critical Failure|Success|Failure)\b|Heightened \()")]
    private static partial Regex DegreeGlue();
    [GeneratedRegex(@"^(.*\)|\d+|@item\.\w+)d(\d+)([+-]\d+)?$")]
    private static partial Regex DiceFormula();
    [GeneratedRegex(@"[ \t]+")]
    private static partial Regex Spaces();
}
