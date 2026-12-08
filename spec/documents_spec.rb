describe Documentrix::Documents do
  let :client do
    double('Camel::Client', embeddings: nil)
  end

  let :model do
    'mxbai-embed-large'
  end

  let :documents do
    described_class.new client:, model:
  end

  it 'can be instantiated' do
    expect(documents).to be_a described_class
  end

  it 'no texts can be added to it' do
    expect(documents.add([])).to eq documents
  end

  it 'texts can be added to it' do
    expect(client).to receive(:embeddings).
      with(model:, input: %w[ foo bar ], options: {}).
      and_return(double(data: [ double(embedding: [ 0.1 ]), double(embedding: [ 0.2 ]) ]))
    expect(documents.add(%w[ foo bar ])).to eq documents
    expect(documents.exist?('foo')).to eq true
    expect(documents.exist?('bar')).to eq true
    expect(documents['foo']).to be_a Documentrix::Documents::Record
  end

  it 'a text can be added to it' do
    expect(client).to receive(:embeddings).
      with(model:, input: %w[ foo ], options: {}).
      and_return(double(data: [ double(embedding: [ 0.1 ]) ]))
    expect(documents << 'foo').to eq documents
    expect(documents.exist?('foo')).to eq true
    expect(documents.exist?('bar')).to eq false
    expect(documents['foo']).to be_a Documentrix::Documents::Record
  end

  it 'a text with can be added to it' do
    expect(client).to receive(:embeddings).
      with(model:, input: %w[ foo ], options: {}).
      and_return(double(data: [ double(embedding: [ 0.1 ]) ]))
    expect_any_instance_of(Documentrix::Utils::Tags).to\
      receive(:add).with('bar.rb', source: '/foo/bar.rb')
    expect(documents.add('foo', source: '/foo/bar.rb')).to eq documents
    expect(documents.exist?('foo')).to eq true
    expect(documents.exist?('bar')).to eq false
    expect(documents['foo']).to be_a Documentrix::Documents::Record
  end

  it 'can find strings' do
    expect(client).to receive(:embeddings).
      with(model:, input: [ 'foo' ], options: {}).
      and_return(double(data: [ double(embedding: [ 0.1 ]) ]))
    expect(documents << 'foo').to eq documents
    expect(client).to receive(:embeddings).
      with(model:, input: 'foo', options: {}).
      and_return(double(data: [ double(embedding: [ 0.1 ]) ]))
    records = documents.find('foo')
    expect(records).to eq [
      Documentrix::Documents::Record[text: 'foo', embedding: [ 0.1 ], similarity: 1.0 ]
    ]
    expect(records[0].to_s).to eq '#<Documentrix::Documents::Record "foo" 1.0>'
  end

  it 'can find only tagged strings' do
    expect(client).to receive(:embeddings).
      with(model:, input: [ 'foo' ], options: {}).
      and_return(double(data: [ double(embedding: [ 0.1 ]) ]))
    expect(documents.add('foo', tags: %w[ test ])).to eq documents
    expect(client).to receive(:embeddings).
      with(model:, input: 'foo', options: {}).
      and_return(double(data: [ double(embedding: [ 0.1 ]) ]))
    records = documents.find('foo', tags: %w[ nix ])
    expect(records).to eq []
    expect(client).to receive(:embeddings).
      with(model:, input: 'foo', options: {}).
      and_return(double(data: [ double(embedding: [ 0.1 ]) ]))
    records = documents.find('foo', tags: %w[ test ])
    expect(records).to eq [
      Documentrix::Documents::Record[text: 'foo', embedding: [ 0.1 ], similarity: 1.0 ]
    ]
    expect(records[0].to_s).to eq '#<Documentrix::Documents::Record "foo" #test 1.0>'
  end

  it 'can find strings conditionally' do
    expect(client).to receive(:embeddings).
      with(model:, input: [ 'foobar' ], options: {}).
      and_return(double(data: [ double(embedding: [ 0.01 ]) ]))
    expect(client).to receive(:embeddings).
      with(model:, input: [ 'foo' ], options: {}).
      and_return(double(data: [ double(embedding: [ 0.1 ]) ]))
    expect(documents << 'foobar').to eq documents
    expect(documents << 'foo').to eq documents
    expect(client).to receive(:embeddings).at_least(:once).
      with(model:, input: 'foo', options: {}).
      and_return(double(data: [ double(embedding: [ 0.1 ]) ]))
    records = documents.find_where('foo', text_count: 1)
    expect(records).to eq [
      Documentrix::Documents::Record[text: 'foo', embedding: [ 0.1 ], similarity: 1.0 ],
    ]
    records = documents.find_where('foo', text_size: 3)
    expect(records).to eq [
      Documentrix::Documents::Record[text: 'foo', embedding: [ 0.1 ], similarity: 1.0 ],
    ]
    records = documents.find_where('foo')
    expect(records).to eq [
      Documentrix::Documents::Record[text: 'foo', embedding: [ 0.1 ], similarity: 1.0 ],
      Documentrix::Documents::Record[text: 'foobar', embedding: [ 0.1 ], similarity: 1.0 ],
    ]
  end


  context 'it uses cache' do
    before do
      allow(client).to receive(:embeddings).
        with(model:, input: %w[ foo ], options: {}).
        and_return(double(data: [ double(embedding: [ 0.1 ]) ]))
    end

    it 'can delete texts' do
      expect(documents << 'foo').to eq documents
      expect {
        documents.delete('foo')
      }.to change { documents.exist?('foo') }.from(true).to(false)
    end

    it 'tracks size' do
      expect {
        expect(documents << 'foo').to eq documents
      }.to change { documents.size }.from(0).to(1)
    end

    it 'can clear texts' do
      expect(documents << 'foo').to eq documents
      expect {
        documents.clear
      }.to change { documents.size }.from(1).to(0)
    end

    it 'can clear texts with tags' do
      expect(client).to receive(:embeddings).
        with(model:, input: %w[ bar ], options: {}).
        and_return(double(data: [ double(embedding: [ 0.1 ]) ]))
      expect(documents.add('foo', tags: %w[ test ])).to eq documents
      expect(documents.add('bar', tags: %w[ test2 ])).to eq documents
      expect(documents.tags.to_a).to eq %w[ test test2 ]
      expect {
        documents.clear tags: 'test'
      }.to change { documents.size }.from(2).to(1)
      expect {
        documents.clear tags: :test2
      }.to change { documents.size }.from(1).to(0)
    end

    it 'can remove sources' do
      allow(client).to receive(:embeddings).at_least(:once).
        and_return(double(data: [ double(embedding: [ 0.1 ]) ]))

      documents.add('foo', source: 'source1')
      documents.add('bar', source: 'source1')
      documents.add('baz', source: 'source2')

      expect(documents.size).to eq 3

      documents.source_remove('source1')

      expect(documents.size).to eq 1
      expect(documents.exist?('baz')).to be true
      expect(documents.exist?('foo')).to be false
      expect(documents.exist?('bar')).to be false
    end

    it 'returns collections' do
      expect(documents.collections).to eq [ :default ]
    end

    it 'can rename collections' do
      documents.collection = :foo
      documents << 'foo'
      expect(documents.collections).to eq %i[ default foo ]
      documents.rename_collection(:bar)
      expect(documents.collection).to eq :bar
      expect(documents.collections).to eq %i[ default bar ]
      expect(documents.exist?('foo')).to be true
    end

    it 'cannot rename collections into already existing ones' do
      documents.collection = :foo
      documents << 'foo'
      expect(documents.collections).to eq %i[ default foo ]
      documents.collection = :bar
      documents << 'foo'
      expect(documents.collections).to eq %i[ default foo bar ]
      expect {
        documents.rename_collection(:foo)
      }.to raise_error(ArgumentError, 'new collection foo already exists!')
    end

    it 'can change collection' do
      expect(documents.instance_eval { @cache }).to receive(:prefix=).
        with(/#@collection/).and_call_original
      expect { documents.collection = :new_collection }.
        to change { documents.collection }.
        from(:default).
        to(:new_collection)
    end

    it 'returns unique sources' do
      allow(client).to receive(:embeddings).and_return(double(data: [ double(embedding: [ 0.1 ]) ]))
      documents.add('foo', source: 's1')
      documents.add('bar', source: 's1')
      documents.add('baz', source: 's2')
      expect(documents.sources).to match_array %w[ s1 s2 ]
    end

    it 'can iterate over records' do
      allow(client).to receive(:embeddings).and_return(double(data: [ double(embedding: [ 0.1 ]) ]))
      documents.add('foo')
      documents.add('bar')
      records = []
      documents.each_record { |r| records << r }
      expect(records.size).to eq 2
      expect(records.map(&:text)).to match_array %w[ foo bar ]
    end

    it 'returns an enumerator for each_record' do
      allow(client).to receive(:embeddings).and_return(double(data: [ double(embedding: [ 0.1 ]) ]))
      documents.add('foo')
      documents.add('bar')
      expect(documents.each_record).to be_a Enumerator
      expect(documents.each_record.map(&:text)).to match_array %w[ foo bar ]
    end

    it 'can retrieve records filtered by tag' do
      allow(client).to receive(:embeddings).and_return(double(data: [ double(embedding: [ 0.1 ]) ]))
      documents.add('foo', tags: %w[ test ])
      documents.add('bar', tags: %w[ other ])
      expect(documents.records(tags: 'test').map(&:text)).to eq %w[ foo ]
    end

    it 'can retrieve records matching any of multiple tags' do
      allow(client).to receive(:embeddings).and_return(double(data: [ double(embedding: [ 0.1 ]) ]))
      documents.add('foo', tags: %w[ a ])
      documents.add('bar', tags: %w[ b ])
      documents.add('baz', tags: %w[ c ])
      expect(documents.records(tags: %w[ a c ]).map(&:text)).to match_array(%w[ foo baz ])
    end

    it 'can retrieve records filtered by source' do
      allow(client).to receive(:embeddings).and_return(double(data: [ double(embedding: [ 0.1 ]) ]))
      documents.add('foo', source: 's1')
      documents.add('bar', source: 's2')
      expect(documents.records(sources: 's1').map(&:text)).to eq %w[ foo ]
    end

    it 'can retrieve records filtered by tag and source' do
      allow(client).to receive(:embeddings).and_return(double(data: [ double(embedding: [ 0.1 ]) ]))
      documents.add('foo', tags: %w[ test ], source: 's1')
      documents.add('bar', tags: %w[ test ], source: 's2')
      expect(documents.records(tags: 'test', sources: 's1').map(&:text)).to eq %w[ foo ]
    end

    it 'can retrieve records filtered by multiple sources (OR)' do
      allow(client).to receive(:embeddings).and_return(double(data: [ double(embedding: [ 0.1 ]) ]))
      documents.add('foo', source: 's1')
      documents.add('bar', source: 's2')
      documents.add('baz', source: 's3')
      expect(documents.records(sources: %w[ s1 s3 ]).map(&:text)).to match_array(%w[ foo baz ])
    end

    it 'returns empty records when no records match' do
      allow(client).to receive(:embeddings).and_return(double(data: [ double(embedding: [ 0.1 ]) ]))
      documents.add('foo', tags: %w[ test ], source: 's1')
      expect(documents.records(sources: 's2')).to eq []
    end
  end

  context 'source management' do
    before do
      allow(documents).to receive(:compute_file_digest).and_return('d1')
      allow(documents.cache).to receive(:compute_file_digest).and_return('d1')

      allow(client).to receive(:embeddings).and_return(double(data: [ double(embedding: [ 0.1 ]) ]))
    end

    it 'can check if a source exists' do
      documents.add('foo', source: 's1')
      expect(documents.source_exist?('s1')).to be true
      expect(documents.source_exist?('s2')).to be false
    end

    it 'can determine if a source is modified' do
      documents.add('foo', source: 's1')

      # Case 1: Source is up to date
      expect(documents.source_modified?('s1')).to be false

      # Case 2: Source is missing
      expect(documents.source_modified?('s2')).to be true

      # Case 3: Digest changed - mock both to return the new digest
      allow(documents).to receive(:compute_file_digest).with('s1').and_return('d2')
      allow(documents.cache).to receive(:compute_file_digest).with('s1').and_return('d2')
      expect(documents.source_modified?('s1')).to be true
    end

    it 'does not update the source if the digest matches' do
      documents.add('foo', source: 's1')

      expect(client).not_to receive(:embeddings)
      documents.source_update(['foo'], source: 's1')
      expect(documents.exist?('foo')).to be true
    end

    it 'updates the source if the digest has changed' do
      documents.add('foo', source: 's1')

      # Simulate a file change by updating the digest
      allow(documents).to receive(:compute_file_digest).with('s1').and_return('d2')
      allow(documents.cache).to receive(:compute_file_digest).with('s1').and_return('d2')

      expect(client).to receive(:embeddings).once
      documents.source_update(['bar'], source: 's1')

      expect(documents.exist?('bar')).to be true
      expect(documents.exist?('foo')).to be false
    end

    it 'updates the source if it is an URL' do
      expect(client).to receive(:embeddings).once
      documents.source_update('foo', source: 'https://www.example.com/s1')
      expect(documents.exist?('foo')).to be true
    end
  end
end
