require_relative 'event_helper'

class DiscoveryTest < EventTestCase
  # Codes that a paper or a character shows somewhere in the world.
  SHOWN = %w[gH0STT eeZZZ PENgin GOLDDD imRich 4NG3L suFFer CRO55 Bictry fknLSE
             sOCKs BLOOD HVmtl UPgrad n3oS0L Alexie cATCH fl0ppy h0kaGe hHihHa
             ABAIOG]

  def every_message
    lists = GameData.common_events.compact.map(&:list)
    Dir["#{GameData::DIR}/Map[0-9]*.rvdata2"].each do |file|
      next if File.size(file) == 0
      GameData.load(File.basename(file, '.rvdata2')).events.each_value do |event|
        event.pages.each { |page| lists << page.list }
      end
    end
    lists.flatten.select { |c| c.code == 401 }.map { |c| c.parameters[0] }
  end

  def test_every_code_shown_in_the_world_is_discovered
    every_message.each { |text| $game_message.add(text) }
    assert_equal SHOWN.sort, SecretCodes.discovered.sort
  end

  def test_discoveries_outlive_the_playthrough
    $game_message.add('It\'s written \C[3]"PENgin"\C[0]. Whatever that means.')
    new_game
    SecretStore.reload
    assert_equal ['PENgin'], SecretCodes.discovered
  end

  def test_joke_and_hidden_codes_are_never_listed
    ['"Gaster"', '"123456"', '"credit"', '"douGGG"'].each { |t| $game_message.add(t) }
    assert_equal [], SecretCodes.discovered
  end

  def type(code)
    SceneManager.typed << code
    run_event [RPG::EventCommand.new(303, 0, [10, 6]), RPG::EventCommand.new]
  end

  def test_typing_a_code_discovers_it
    type 'gothBF'
    assert_equal ['gothBF'], SecretCodes.discovered
  end

  def test_typing_engage_alone_does_not_discover_it
    type 'ENGAGE'
    assert_equal [], SecretCodes.discovered
  end

  def test_solving_the_engage_puzzle_discovers_it
    SceneManager.typed.concat %w[ENGAGE RIDLEY MOTHER FUCKER]
    run_event $data_common_events[21].list, 'Write down', 'Yes', 'Nah'
    assert_includes $game_party.ids, 27
    assert_includes SecretCodes.discovered, 'ENGAGE'
  end
end
