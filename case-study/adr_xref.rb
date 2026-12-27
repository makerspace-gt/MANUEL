# Links between ADRs like xref:0038-name.adoc[ADR 38] go from file to file on GitHub. The case study holds all
# ADRs in one page, where such a link pointed to 0038-name.html, which does not exist. While an ADR is included,
# this turns the link into <<adr-0038,ADR 38>>, so it jumps to the anchor [[adr-0038]] in the appendix, in HTML and
# PDF. Loaded with -r ./case-study/adr_xref.rb, see docs/adr/0015-hausarbeit-in-asciidoc-schreiben.adoc.
require 'asciidoctor/extensions'

class AdrXrefIncludeProcessor < Asciidoctor::Extensions::IncludeProcessor
  ADR = %r{docs/adr/\d{4}-[^/]+\.adoc\z}
  XREF = /xref:(\d{4})-[^\[\s#]+\.adoc(?:#[^\[\s]*)?\[([^\]]*)\]/

  def handles?(target)
    target.match?(ADR)
  end

  def process(_doc, reader, target, attributes)
    path = File.expand_path(target, reader.dir)
    text = File.read(path, encoding: 'UTF-8').gsub(XREF) do
      label = Regexp.last_match(2).empty? ? "ADR #{Regexp.last_match(1).to_i}" : Regexp.last_match(2)
      "<<adr-#{Regexp.last_match(1)},#{label}>>"
    end
    reader.push_include(text, path, target, 1, attributes)
  end
end

Asciidoctor::Extensions.register do
  include_processor AdrXrefIncludeProcessor
end
