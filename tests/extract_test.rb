require 'minitest/autorun'
require 'tmpdir'
require 'zlib'
require_relative '../tools/lang/extract'

# Small made-up game data, dumped the way the engine stores it.
module ExtractFixture
  class EventCommand
    def initialize(code, params); @code, @parameters = code, params; end
  end
  class Page; def initialize(list); @list = list; end; end
  class Event; def initialize(name, pages); @name, @pages = name, pages; end; end
  class Map; def initialize(events); @display_name, @events = 'Old Town', events; end; end
  class Skill
    def initialize(name, description); @name, @description = name, description; end
  end
end

class ExtractTest < Minitest::Test
  def setup
    @dir = Dir.mktmpdir
    @data, @scripts, @out = %w[Data Scripts Languages].map { |n| File.join(@dir, n) }
    [@data, @scripts].each { |d| Dir.mkdir(d) }
    talk = [[101, ['', 0, 0, 2]], [401, ['Hello.']], [401, ['Bye.']],
            [102, [['Yes', 'No'], 2]], [101, ['', 0, 0, 2]], [401, ['Hello.']], [401, ['Bye.']]]
    list = talk.map { |code, params| ExtractFixture::EventCommand.new(code, params) }
    dump 'Map001', ExtractFixture::Map.new(1 => ExtractFixture::Event.new('Guide', [ExtractFixture::Page.new(list)]))
    File.binwrite(File.join(@data, 'Map002.rvdata2'), '')
    dump 'Skills', [nil, ExtractFixture::Skill.new('Bite', "Hurts\r\none enemy.")]
    File.write(File.join(@scripts, '002 _ Vocab.rb'), %(  ShopBuy         = "Buy"\n  ObtainGold      = "You found %s\\\\G."\n))
  end

  def teardown
    FileUtils.remove_entry(@dir)
  end

  def dump(name, value)
    File.binwrite(File.join(@data, "#{name}.rvdata2"), Marshal.dump(value))
  end

  def extract
    LangExtract.run(@data, @scripts, @out, ['es'])
  end

  def lines(file)
    File.read(File.join(@out, 'es', file), :encoding => 'UTF-8').split("\n")
  end

  def entry(english, translation = '')
    "#{'%08x' % Zlib.crc32(english.gsub('<br>', "\n"))};;;#{english};;;#{translation}"
  end

  def test_a_map_lists_each_text_once_with_an_empty_translation
    extract
    entries = lines('Map001.txt').reject { |l| l.start_with?('#') }
    assert_equal [entry('Old Town'), entry('Hello.<br>Bye.'), entry('Yes'), entry('No')], entries
    assert_equal [], lines('Map001.txt').grep(/^# Event/)
  end

  def test_database_and_menu_words_are_listed
    extract
    assert_includes lines('database.txt'), entry('Bite')
    assert_includes lines('database.txt'), entry('Hurts<br>one enemy.')
    assert_includes lines('menus.txt'), entry('Buy')
    assert_includes lines('menus.txt'), entry('You found %s\\G.')
  end

  def test_the_mods_own_words_are_listed_with_the_menus
    extract
    assert_includes lines('menus.txt'), entry('Write down')
  end

  # An ID only matches if the listed text is exactly what the mod shows.
  def test_the_listed_words_are_still_in_the_mod
    source = %w[121_languages 129_codes_and_extras].map do |name|
      File.read(File.expand_path("../mod/#{name}.rb", __dir__), :encoding => 'UTF-8')
    end.join.gsub('\\\\', '\\')
    LangExtract.mod_strings.each do |text|
      text.split("\n").each { |piece| assert_includes source, piece }
    end
  end

  def test_running_again_keeps_translations_and_comments_are_not_needed
    extract
    path = File.join(@out, 'es', 'Map001.txt')
    File.write(path, File.read(path).sub(entry('Yes'), entry('Yes', 'Sí')))
    extract
    assert_includes lines('Map001.txt'), entry('Yes', 'Sí')
  end
end
