# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ChatwootApp do
  describe '.extensions with custom dir' do
    it 'includes custom when custom dir exists' do
      expect(ChatwootApp.custom?).to be(true)
      expect(ChatwootApp.extensions).to include('custom')
    end
  end
end
