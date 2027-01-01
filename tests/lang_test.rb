# encoding: utf-8
require_relative 'event_helper'

class LangTest < Minitest::Test
  def setup
    @dir = Dir.mktmpdir
    $game_map = nil
    Lang.dir = File.join(@dir, 'Languages')
    Lang.saved_path = File.join(@dir, 'Language.txt')
    pack 'es', 'database.txt', ['Bite', 'Mordisco'], ['Hurts.', 'Duele.'], ['Buy', 'Comprar'],
         ["One\ntwo", "Uno\ndos"], ['Untouched', ''], ['Nerd', 'Empollón'], ['Zack', 'NO']
    pack 'es', 'Map001.txt', ['Hello.', 'Hola.']
    pack 'es', 'Map002.txt', ['Hello.', 'Buenas.']
    File.write(File.join(Lang.dir, 'es', 'info.txt'), "# c\nname;;;Español\nfont;;;\n", :encoding => 'UTF-8')
    Lang.use('es')
  end

  def teardown
    Lang.use(nil)
    FileUtils.remove_entry(@dir)
  end

  def pack(code, file, *entries)
    Dir.mkdir(Lang.dir) unless File.directory?(Lang.dir)
    folder = File.join(Lang.dir, code)
    Dir.mkdir(folder) unless File.directory?(folder)
    lines = entries.map do |english, translated|
      ['%08x' % Zlib.crc32(english), english.gsub("\n", '<br>'), translated.gsub("\n", '<br>')].join(";;;")
    end
    File.write(File.join(folder, file), "\uFEFF# comment\r\n" + lines.join("\r\n"), :encoding => 'UTF-8')
  end

  def test_text_is_translated_and_empty_or_unknown_text_stays_english
    assert_equal 'Mordisco', Lang.t('Bite')
    assert_equal "Uno\ndos\n", Lang.t("One\ntwo\n")
    assert_equal 'Untouched', Lang.t('Untouched')
    assert_equal 'Unknown', Lang.t('Unknown')
  end

  def test_the_current_map_decides_between_two_translations
    $game_map = Struct.new(:map_id).new(2)
    assert_equal 'Buenas.', Lang.t('Hello.')
    $game_map = Struct.new(:map_id).new(1)
    assert_equal 'Hola.', Lang.t('Hello.')
  end

  def test_the_languages_on_offer_and_the_remembered_choice
    assert_equal [['en', 'English'], ['es', 'Español']], Lang.available
    Lang.choose('es')
    Lang.use(nil)
    assert_equal 'Bite', Lang.t('Bite')
    Lang.start
    assert_equal 'Mordisco', Lang.t('Bite')
  end

  def info(code, name)
    File.write(File.join(Lang.dir, code, 'info.txt'), "name;;;#{name}\n", :encoding => 'UTF-8')
  end

  def test_a_language_without_any_translation_is_not_offered
    pack 'fr', 'database.txt', ['Bite', ''], ['Hurts.', '']
    info 'fr', 'Français'
    assert_equal ['en', 'es'], Lang.available.map { |code, _| code }
  end

  def test_with_nothing_translated_there_is_no_choice_to_make
    Lang.dir = File.join(@dir, 'blank')
    pack 'en', 'database.txt', ['Bite', '']
    info 'en', 'English'
    pack 'fr', 'database.txt', ['Bite', '']
    info 'fr', 'Français'
    assert_equal [], Lang.available
  end

  def test_a_text_may_end_in_a_semicolon
    pack 'es', 'x.txt', ['Wink ;', 'Guiño ;']
    Lang.use('es')
    assert_equal 'Guiño ;', Lang.t('Wink ;')
  end

  def test_database_words_are_translated_but_not_character_names
    assert_equal 'Mordisco', RPG::Skill.new('Bite').name
    assert_equal 'Duele.', RPG::Skill.new('x', 'Hurts.').description
    assert_equal 'Zack', RPG::Actor.new('Zack').name
    actor = Game_Actor.new('Zack')
    actor.nickname = 'Nerd'
    assert_equal 'Empollón', actor.nickname
    assert_equal 'Nerd', actor.instance_variable_get(:@nickname), 'the save keeps English'
  end

  def test_drawn_words_and_battle_terms_change_and_change_back
    bitmap = Bitmap.new(10, 10)
    bitmap.draw_text(0, 0, 10, 10, 'Bite')
    assert_equal ['Mordisco'], bitmap.texts
    assert_equal 'Comprar', Vocab::ShopBuy
    Lang.use(nil)
    assert_equal 'Buy', Vocab::ShopBuy
  end

  def test_windows_translate_before_reading_text_codes
    pack 'es', 'x.txt', ['\\C[2]Hi', '\\C[2]Hola']
    Lang.use('es')
    assert_equal "\eC[2]Hola", Window_Base.new.convert_escape_characters('\\C[2]Hi')
  end

  # Ten pixels a letter; codes take no room.
  def wrap(text, width)
    Lang.wrap(text, width) { |s| s.size * 10 }
  end

  def test_long_lines_wrap_between_words
    assert_equal "Name:\n\eC[2]uno dos\eC[0]\ntres", wrap("Name:\n\eC[2]uno dos\eC[0] tres", 70)
  end

  def test_japanese_wraps_between_characters_but_not_before_a_full_stop
    assert_equal "ああ\nあ。", wrap('あああ。', 30)
  end
end
