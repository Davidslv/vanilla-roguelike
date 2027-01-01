# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Vanilla::Systems::MonsterAISystem do
  let(:world) { instance_double('Vanilla::World', subscribe: nil) }
  let(:system) { described_class.new(world) }
  let(:movement_system) { instance_double('Vanilla::Systems::MovementSystem') }

  # A straight 1x5 corridor with every cell linked to its eastern neighbour:
  # (0,0)-(0,1)-(0,2)-(0,3)-(0,4)
  let(:grid) do
    Vanilla::MapUtils::Grid.new(1, 5).tap do |g|
      (0..3).each { |col| g[0, col].link(cell: g[0, col + 1], bidirectional: true) }
    end
  end

  # Player sits at the east end of the corridor.
  let(:player) do
    Vanilla::Entities::Entity.new.tap do |e|
      e.add_tag(:player)
      e.add_component(Vanilla::Components::PositionComponent.new(row: 0, column: 4))
      e.add_component(Vanilla::Components::FactionComponent.new(faction_id: Vanilla::Factions::HERO, hostile_to: [Vanilla::Factions::MONSTER]))
    end
  end

  # Each context overrides these to position the monster and shape what it sees.
  let(:monster_column) { 0 }
  let(:monster_hostile) { true }
  let(:monster_sees) { [[0, 4]] } # tiles currently visible to the monster
  let(:monster) do
    Vanilla::Entities::Entity.new.tap do |e|
      e.add_tag(:monster)
      e.add_component(Vanilla::Components::PositionComponent.new(row: 0, column: monster_column))
      e.add_component(Vanilla::Components::MovementComponent.new(active: true))
      hostile_to = monster_hostile ? [Vanilla::Factions::HERO] : []
      e.add_component(Vanilla::Components::FactionComponent.new(faction_id: Vanilla::Factions::MONSTER, hostile_to: hostile_to))
      visibility = Vanilla::Components::VisibilityComponent.new(vision_radius: 5)
      monster_sees.each { |(row, col)| visibility.add_visible_tile(row, col) }
      e.add_component(visibility)
    end
  end

  let(:player_present) { true }

  before do
    allow(world).to receive(:find_entity_by_tag).with(:player).and_return(player_present ? player : nil)
    allow(world).to receive_messages(grid: grid, query_entities: [monster], systems: [[movement_system, 2]])
    allow(movement_system).to receive(:is_a?).with(Vanilla::Systems::MovementSystem).and_return(true)
    allow(movement_system).to receive(:move)
  end

  it 'acts on turn_ended, after the player has acted (#229)' do
    system
    expect(world).to have_received(:subscribe).with(:turn_ended, system)
  end

  describe '#update' do
    it 'moves nobody: monsters only act when a turn ends (#224)' do
      system.update(nil)
      expect(movement_system).not_to have_received(:move)
    end
  end

  describe '#handle_event(:turn_ended)' do
    context 'when a hostile player is visible' do
      it 'steps one cell toward the player' do
        system.handle_event(:turn_ended, { turn: 1 })
        # From (0,0) the only lower-distance neighbour is (0,1), which lies east.
        expect(movement_system).to have_received(:move).with(monster, :east)
      end
    end

    context 'when the monster is adjacent to the player' do
      let(:monster_column) { 3 }

      it 'moves toward the player\'s cell (MovementSystem turns it into a bump)' do
        system.handle_event(:turn_ended, { turn: 1 })
        expect(movement_system).to have_received(:move).with(monster, :east)
      end
    end

    context 'when the monster cannot see the player' do
      let(:monster_sees) { [] }

      it 'does not move' do
        system.handle_event(:turn_ended, { turn: 1 })
        expect(movement_system).not_to have_received(:move)
      end
    end

    context 'when the target is not hostile to the monster' do
      let(:monster_hostile) { false }

      it 'does not move' do
        system.handle_event(:turn_ended, { turn: 1 })
        expect(movement_system).not_to have_received(:move)
      end
    end

    context 'when there is no player' do
      let(:player_present) { false }

      it 'does nothing' do
        system.handle_event(:turn_ended, { turn: 1 })
        expect(movement_system).not_to have_received(:move)
      end
    end

    context 'when the monster is a slow zombie (#188)' do
      before { monster.add_component(Vanilla::Components::TraitComponent.new(name: :slow)) }

      it 'stands still on odd turns' do
        system.handle_event(:turn_ended, { turn: 1 })
        expect(movement_system).not_to have_received(:move)
      end

      it 'steps toward the player on even turns' do
        system.handle_event(:turn_ended, { turn: 2 })
        expect(movement_system).to have_received(:move).with(monster, :east)
      end
    end

    context 'when the monster is an erratic bat (#188)' do
      before { monster.add_component(Vanilla::Components::TraitComponent.new(name: :erratic)) }

      let(:monster_column) { 2 } # links west and east, so a random step can go either way

      def directions_over(turns)
        srand(42)
        moves = []
        allow(movement_system).to receive(:move) { |_monster, direction| moves << direction }
        turns.times { |turn| system.handle_event(:turn_ended, { turn: turn + 1 }) }
        moves
      end

      it 'moves every turn' do
        expect(directions_over(100).size).to eq(100)
      end

      it 'steps at random about half the time, so it sometimes flies away from the player' do
        directions = directions_over(400)
        # Half the steps are random, and half of those go west: about 100 of 400.
        expect(directions.count(:west)).to be_between(60, 140)
        expect(directions.count(:east)).to be > directions.count(:west)
      end

      it 'rolls the same steps for the same seed' do
        first_run = directions_over(50)
        expect(directions_over(50)).to eq(first_run)
      end
    end

    context 'when the monster is fleeing with stolen gold (#189)' do
      let(:monster_column) { 2 }

      before { monster.add_component(Vanilla::Components::FleeingComponent.new(stolen_gold: 5)) }

      it 'steps away from the player' do
        system.handle_event(:turn_ended, { turn: 1 })
        expect(movement_system).to have_received(:move).with(monster, :west)
      end

      context 'when it is cornered at the far end' do
        let(:monster_column) { 0 }

        it 'stays put' do
          system.handle_event(:turn_ended, { turn: 1 })
          expect(movement_system).not_to have_received(:move)
        end
      end
    end
  end
end
