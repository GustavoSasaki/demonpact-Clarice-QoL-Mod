require_relative 'event_helper'

class SaveSlotsTest < Minitest::Test
  def test_there_are_33_save_slots
    assert_equal 33, DataManager.savefile_max
  end
end
