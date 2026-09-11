function [bearing,errorDeg]=offlineBearingObservation(exact,point,channel,cfg, ...
    options,measurementIndex,noiseStream,channelBias)
%OFFLINEBEARINGOBSERVATION Generate a bounded, optionally quantized bearing.
bound=cfg.BearingError;
switch options.ErrorMode
    case "fixed_hash"
        phase=point(1)*0.0129898+point(2)*0.078233+channel*3.117+ ...
            options.NoiseSeed*0.000104729;
        value=sin(phase)*43758.5453;
        errorDeg=bound*(2*(value-floor(value))-1);
    case "iid_uniform"
        errorDeg=bound*(2*rand(noiseStream)-1);
    case "channel_bias"
        errorDeg=channelBias(channel);
    case "boundary_alternating"
        errorDeg=bound*(2*mod(measurementIndex+channel,2)-1);
end
target=exact+errorDeg;
if options.QuantizeBearing
    lower=ceil((exact-bound)*100-1e-10);
    upper=floor((exact+bound)*100+1e-10);
    centidegree=min(max(round(target*100),lower),upper);
    bearing=mod(centidegree/100,360);
else
    bearing=mod(target,360);
end
errorDeg=mod(bearing-exact+180,360)-180;
end
