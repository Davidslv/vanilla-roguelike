# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Vanilla::Systems::RenderSystem do
  let(:world) { Vanilla::World.new }
  let(:player) { Vanilla::EntityFactory.create_player(0, 0) }
  let(:system) { described_class.new(world, 1, 42) }

  def hud(line)
    system.send(:update_renderer_info)
    renderer = system.instance_variable_get(:@renderer)
    original = $stdout
    $stdout = StringIO.new
    renderer.draw_grid(Vanilla::MapUtils::Grid.new(2, 2), 'BinaryTree')
    $stdout.string.lines[line].chomp
  ensure
    $stdout = original
  end

  before { world.add_entity(player) }

  it "passes the player's experience to the HUD (#185)" do
    experience = player.get_component(:experience)
    experience.level = 3
    experience.xp = 31

    expect(hud(1)).to include('Lv 3 (XP 31/40)')
  end

  it "passes the player's gold to the HUD (#235)" do
    player.get_component(:currency).value = 25

    expect(hud(1)).to include('Gold 25')
  end

  it 'passes the turn count to the HUD (#235)' do
    world.end_turn

    expect(hud(0)).to include('Turn 1')
  end
end
