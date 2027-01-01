#!/usr/bin/env ruby
# Checks the language packs and says how much of each is translated.
# Usage: tools/lang/check.rb [LANGUAGES_FOLDER]
require_relative 'pack'

module LangCheck
  # Text codes such as \C[3], \N[1] and \G, and the %s filled in by the game.
  CODE = /\\[A-Za-z]+(?:\[\d+\])?|\\[.|!><^{}$]|%s/

  class << self
    def packs(root)
      Dir.glob('*/*.txt', :base => root).sort.reject { |f| f.end_with?('/info.txt') }
    end

    def problems(root)
      packs(root).flat_map do |file|
        text = File.read(File.join(root, file), :encoding => 'BOM|UTF-8')
        next ["#{file}: is not saved as UTF-8"] unless text.valid_encoding?
        text.split(/\r?\n/).each_with_index.map do |line, i|
          problem = line_problem(line)
          problem && "#{file}:#{i + 1}: #{problem}"
        end.compact
      end
    end

    def progress(root)
      packs(root).group_by { |f| f.split('/').first }.map do |code, files|
        entries = files.flat_map { |f| Pack.entries(File.join(root, f)) }
        done = entries.count { |entry| !entry[2].to_s.empty? }
        [code, entries.empty? ? 0 : done * 100 / entries.size]
      end.to_h
    end

    private

    def line_problem(line)
      return if line.empty? || line.start_with?('#')
      id, english, translation, *rest = line.split(Pack::SPLIT, -1)
      unless translation && rest.empty?
        return 'needs an ID, the English and the translation, separated by ;;;'
      end
      unless id == Pack.id(Pack.unescape(english))
        return 'the ID does not match the English; do not edit either'
      end
      return if translation.empty?
      have = translation.scan(CODE).map(&:upcase)
      lost = english.scan(CODE).reject do |code|
        at = have.index(code.upcase)
        have.delete_at(at) if at
      end
      "the translation must keep #{lost.join(' ')}" unless lost.empty?
    end
  end
end

if $PROGRAM_NAME == __FILE__
  root = ARGV[0] || 'Languages'
  found = LangCheck.problems(root)
  puts found
  LangCheck.progress(root).each { |code, percent| puts "#{code}: #{percent}% translated" }
  puts "#{found.size} problem(s)"
  exit(found.empty? ? 0 : 1)
end
