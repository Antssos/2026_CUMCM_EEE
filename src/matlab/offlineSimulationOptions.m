function options=offlineSimulationOptions(seed,overrides)
%OFFLINESIMULATIONOPTIONS Normalize reproducible offline-randomness settings.
if nargin<2||isempty(overrides), overrides=struct(); end
if ~isstruct(overrides)||~isscalar(overrides)
    error("offlineSimulationOptions:InvalidOverrides", ...
        "Offline simulation overrides must be a scalar structure.");
end
defaults=struct(ScenarioSeed=double(seed),NoiseSeed=double(seed), ...
    ErrorMode="fixed_hash",QuantizeBearing=true);
unknown=setdiff(fieldnames(overrides),fieldnames(defaults));
if ~isempty(unknown)
    error("offlineSimulationOptions:UnknownOption", ...
        "Unknown offline simulation option: %s",unknown{1});
end
options=defaults;
names=fieldnames(overrides);
for k=1:numel(names), options.(names{k})=overrides.(names{k}); end
validateSeed(options.ScenarioSeed,"ScenarioSeed");
validateSeed(options.NoiseSeed,"NoiseSeed");
mode=string(options.ErrorMode);
validModes=["fixed_hash","iid_uniform","channel_bias","boundary_alternating"];
if ~isscalar(mode)||~any(mode==validModes)
    error("offlineSimulationOptions:InvalidErrorMode", ...
        "ErrorMode must be fixed_hash, iid_uniform, channel_bias, or boundary_alternating.");
end
if ~isscalar(options.QuantizeBearing)|| ...
        ~(islogical(options.QuantizeBearing)||isnumeric(options.QuantizeBearing))
    error("offlineSimulationOptions:InvalidQuantization", ...
        "QuantizeBearing must be a logical scalar.");
end
options.ScenarioSeed=double(options.ScenarioSeed);
options.NoiseSeed=double(options.NoiseSeed);
options.ErrorMode=mode;
options.QuantizeBearing=logical(options.QuantizeBearing);
end

function validateSeed(value,name)
if ~isnumeric(value)||~isscalar(value)||~isfinite(value)||value<0|| ...
        value>2^32-1||value~=fix(value)
    error("offlineSimulationOptions:InvalidSeed", ...
        "%s must be an integer from 0 through 2^32-1.",name);
end
end
