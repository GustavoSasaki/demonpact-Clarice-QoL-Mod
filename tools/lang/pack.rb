# The file format of language packs: one entry a line, as ID, English and
# translation separated by ;;;. Lines starting with # are comments. Line breaks
# inside a text are written as <br>.
require 'zlib'

module Pack
  SEPARATOR = ';;;'
  # The last three of a run, so that a text may end in a semicolon.
  SPLIT = /;;;(?!;)/

  def self.id(text)
    '%08x' % Zlib.crc32(text)
  end

  def self.escape(text)
    text.gsub(/\r?\n/, '<br>').tr("\t", ' ')
  end

  def self.unescape(text)
    text.gsub('<br>', "\n")
  end

  def self.entries(path)
    return [] unless File.exist?(path)
    lines = File.read(path, :encoding => 'BOM|UTF-8').split(/\r?\n/)
    lines.reject { |line| line.empty? || line.start_with?('#') }
         .map { |line| line.split(SPLIT, -1) }
  end
end
