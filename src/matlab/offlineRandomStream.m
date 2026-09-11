function stream=offlineRandomStream(seed,substream)
%OFFLINERANDOMSTREAM Create a private stream without changing global RNG state.
stream=RandStream("mrg32k3a","Seed",double(seed));
stream.Substream=double(substream);
end
