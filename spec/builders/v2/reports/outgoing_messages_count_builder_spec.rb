require 'rails_helper'

RSpec.describe V2::Reports::OutgoingMessagesCountBuilder do
  describe '.supported_group_by?' do
    it 'accepts the documented group_by values' do
      expect(described_class::GROUP_BYS).to contain_exactly('agent', 'team', 'inbox', 'label')
      described_class::GROUP_BYS.each do |group_by|
        expect(described_class.supported_group_by?(group_by)).to be(true)
      end
    end

    it 'rejects any other value' do
      expect(described_class.supported_group_by?('invalid')).to be(false)
    end
  end

  describe '#build' do
    it 'raises for an unsupported group_by' do
      builder = described_class.new(create(:account), { group_by: 'invalid' })

      expect { builder.build }.to raise_error(ArgumentError, /Unsupported group_by/)
    end
  end
end
