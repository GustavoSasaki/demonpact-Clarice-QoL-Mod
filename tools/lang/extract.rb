#!/usr/bin/env ruby
# Writes the language packs from an unpacked game, keeping the translations
# already there. Usage:
#   tools/lang/extract.rb DATA_FOLDER SCRIPTS_FOLDER LANGUAGES_FOLDER [CODE...]
require 'fileutils'
require_relative 'pack'

module RPG; end

module LangExtract
  # Engine types with their own binary form; none of them holds text.
  class Blob
    def self._load(_data); new; end
  end

  DATABASE = %w[Actors Classes Skills Items Weapons Armors Enemies States]
  FIELDS = %w[@name @description @nickname @message1 @message2 @message3 @message4]

  class << self
    def run(data, scripts, out, codes)
      files = collect(data, scripts)
      codes.each do |code|
        FileUtils.mkdir_p(File.join(out, code))
        files.each { |name, items| write(File.join(out, code, name), items) }
      end
    end

    # file name => comments (strings) and texts (one-element arrays), in order
    def collect(data, scripts)
      files = {}
      Dir.glob('Map[0-9]*.rvdata2', :base => data).sort.each do |file|
        map = load_data(File.join(data, file)) or next
        items = [[get(map, :display_name)]]
        events = get(map, :events) || {}
        events.keys.sort.each do |key|
          event = events[key]
          items << "Event: #{get(event, :name)}"
          get(event, :pages).each { |page| items.concat(texts(get(page, :list))) }
        end
        files[file.sub('.rvdata2', '.txt')] = items
      end
      files['common_events.txt'] = listed(data, 'CommonEvents') { |e| texts(get(e, :list)) }
      files['troops.txt'] = listed(data, 'Troops') do |troop|
        (get(troop, :pages) || []).flat_map { |page| texts(get(page, :list)) }
      end
      files['database.txt'] = database(data)
      files['menus.txt'] = vocab(scripts) + ['Mod'] + mod_strings.map { |t| [t] }
      files
    end

    def mod_strings
      Pack.entries(File.join(__dir__, 'mod_strings.txt')).map { |line| Pack.unescape(line[0]) }
    end

    private

    def listed(data, name)
      list = load_data(File.join(data, "#{name}.rvdata2")) || []
      list.compact.flat_map { |e| ["#{name}: #{get(e, :name)}"] + yield(e) }
    end

    def database(data)
      DATABASE.flat_map do |name|
        list = load_data(File.join(data, "#{name}.rvdata2")) || []
        fields = name == 'Actors' ? %w[@description @nickname] : FIELDS
        texts = list.compact.flat_map do |record|
          fields.map { |f| [record.instance_variable_get(f)] }
        end
        ["#{name}"] + texts
      end + system_words(data)
    end

    def system_words(data)
      system = load_data(File.join(data, 'System.rvdata2')) or return []
      terms = get(system, :terms)
      words = [:elements, :skill_types, :weapon_types, :armor_types].flat_map { |k| Array(get(system, k)) }
      words += terms.instance_variables.flat_map { |v| terms.instance_variable_get(v) } if terms
      words << get(system, :currency_unit)
      ['System'] + words.map { |w| [w] }
    end

    def vocab(scripts)
      file = Dir.glob('*Vocab*.rb', :base => scripts).first or return []
      source = File.read(File.join(scripts, file), :encoding => 'UTF-8')
      ['Vocab'] + source.scan(/^\s*\w+\s*=\s*"((?:[^"\\]|\\.)*)"/).map do |(text)|
        [text.gsub(/\\(.)/) { $1 }]
      end
    end

    # The messages and choices of one event command list.
    def texts(list)
      found, block = [], nil
      Array(list).each do |command|
        code, params = get(command, :code), get(command, :parameters)
        if code == 401 || code == 405
          (block ||= []) << params[0]
          next
        end
        found << [block.join("\n")] if block
        block = nil
        params[0].each { |choice| found << [choice] } if code == 102
      end
      found << [block.join("\n")] if block
      found
    end

    def get(object, name)
      object.instance_variable_get("@#{name}")
    end

    def load_data(path)
      return nil unless File.size?(path)
      bytes = File.binread(path)
      begin
        Marshal.load(bytes)
      rescue ArgumentError => e
        name = e.message[%r{undefined class/module ([\w:]+)}, 1] or raise
        define(name.split('::').reject(&:empty?))
        retry
      end
    end

    def define(parts)
      parts.inject(Object) do |space, part|
        next space.const_get(part, false) if space.const_defined?(part, false)
        space.const_set(part, Class.new(Blob))
      end
    end

    def write(path, items)
      done = Pack.entries(path).map { |id, _, translation| [id, translation.to_s] }.to_h
      seen = {}
      lines = []
      items.each do |item|
        next lines << "# #{item}" if item.is_a?(String)
        text = item[0].to_s.dup.force_encoding('UTF-8').gsub(/\r\n/, "\n")
        next if text.strip.empty?
        id = Pack.id(text)
        next if seen[id]
        seen[id] = true
        lines << [id, Pack.escape(text), done[id]].join("\t")
      end
      return if seen.empty?
      File.write(path, lines.join("\n") + "\n", :encoding => 'UTF-8')
    end
  end
end

if $PROGRAM_NAME == __FILE__
  data, scripts, out, *codes = ARGV
  abort 'usage: extract.rb DATA SCRIPTS LANGUAGES [CODE...]' unless out
  codes = Dir.glob('*', :base => out).select { |c| File.directory?(File.join(out, c)) } if codes.empty?
  LangExtract.run(data, scripts, out, codes)
end
