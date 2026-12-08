describe Documentrix::ClientAdapter do
  let :model do
    'test-embed'
  end

  context 'with a Camel client' do
    let :client do
      double('Camel::Client', embeddings: true)
    end

    it 'detects :camel' do
      expect(described_class.new(client).client_type).to eq :camel
    end

    it 'calls .embeddings and unwraps .data' do
      data = [
        double(embedding: [0.1, 0.2]),
        double(embedding: [0.3, 0.4]),
      ]
      expect(client).to receive(:embeddings).
        with(model:, input: %w[ a b ], options: {}).
        and_return(double(data:))
      adapter = described_class.new(client)
      vectors = adapter.fetch_embeddings(model:, input: %w[ a b ])
      expect(vectors).to eq [[0.1, 0.2], [0.3, 0.4]]
    end
  end

  context 'with an Ollama client' do
    let :client do
      double('Ollama::Client', embed: true)
    end

    it 'detects :ollama' do
      expect(described_class.new(client).client_type).to eq :ollama
    end

    it 'calls .embed and unwraps .embeddings' do
      expect(client).to receive(:embed).
        with(model:, input: %w[ a b ], options: {}).
        and_return(double(embeddings: [[0.5, 0.6], [0.7, 0.8]]))
      adapter = described_class.new(client)
      vectors = adapter.fetch_embeddings(model:, input: %w[ a b ])
      expect(vectors).to eq [[0.5, 0.6], [0.7, 0.8]]
    end
  end

  context 'with a client that responds to both' do
    it 'prefers :ollama' do
      client = double('Dual', embed: true, embeddings: true)
      expect(described_class.new(client).client_type).to eq :ollama
    end
  end

  context 'with an unknown client' do
    it 'raises ArgumentError' do
      expect {
        described_class.new(double('Unknown'))
      }.to raise_error(ArgumentError, /does not respond/)
    end
  end
end
