# encoding: utf-8
require_relative 'event_helper'

class LanguageMenuTest < EventTestCase
  def setup
    super
    Lang.dir = File.join(@dir, 'Languages')
    Lang.saved_path = File.join(@dir, 'Language.txt')
    Dir.mkdir(Lang.dir)
    { 'en' => 'English', 'es' => 'Español' }.each do |code, name|
      Dir.mkdir(File.join(Lang.dir, code))
      File.write(File.join(Lang.dir, code, 'info.txt'), "name;;;#{name}\n", :encoding => 'UTF-8')
      next if code == 'en'
      File.write(File.join(Lang.dir, code, 'menus.txt'), "id;;;Yes;;;Sí\n", :encoding => 'UTF-8')
    end
  end

  def teardown
    Lang.use(nil)
    super
  end

  def scene
    Scene_Languages.new.tap { |s| s.start }
  end

  def test_the_title_offers_language_before_endings_and_shutdown
    SecretStore[:endings] = [2]
    assert_equal [:new_game, :continue, :language, :endings, :shutdown], Window_TitleCommand.new.symbols
  end

  def test_the_menu_grows_upwards_and_stays_clear_of_the_bottom
    SecretStore[:endings] = [2]
    menu = Window_TitleCommand.new
    menu.width = 160
    menu.update_placement
    assert_equal 390, menu.y + menu.height
    assert_equal 372, menu.x
  end

  def test_no_entry_without_language_packs
    Lang.dir = File.join(@dir, 'nothing')
    assert_equal [:new_game, :continue, :shutdown], Window_TitleCommand.new.symbols
  end

  def test_the_list_shows_each_language_and_starts_on_the_current_one
    Lang.use('es')
    assert_equal ['English', 'Español'], scene.list.drawn
    assert_equal 1, scene.list.index
  end

  def test_picking_one_remembers_it_and_goes_back
    screen = scene
    screen.list.select(1)
    screen.on_ok
    assert_equal 'es', Lang.code
    assert_equal 'es', File.read(Lang.saved_path)
    assert screen.left
  end
end
