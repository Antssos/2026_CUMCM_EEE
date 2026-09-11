classdef problem4OfflineSimulator < handle
    %PROBLEM4OFFLINESIMULATOR 问题4混合源离线环境与接口响应模拟。

    properties
        HasGroundTruth = true
        SourcePosition
        SourceRadius
        SourceExists
        SourceDirectional
        SourceDirection
        Robot
        SimulationOptions
    end

    properties (Access=private)
        BearingNoiseStream
        ChannelBearingBias
    end

    methods
        function obj = problem4OfflineSimulator(seed, sourceCount, cfg, scenario, options)
            if nargin<4, scenario=[]; end
            if nargin<5, options=struct(); end
            obj.SimulationOptions=offlineSimulationOptions(seed,options);
            obj.BearingNoiseStream=offlineRandomStream(obj.SimulationOptions.NoiseSeed,1);
            biasStream=offlineRandomStream(obj.SimulationOptions.NoiseSeed,2);
            obj.ChannelBearingBias=cfg.BearingError*(2*rand(biasStream,20,1)-1);
            if isempty(scenario)
                channelStream=offlineRandomStream(obj.SimulationOptions.ScenarioSeed,1);
                radialStream=offlineRandomStream(obj.SimulationOptions.ScenarioSeed,2);
                angleStream=offlineRandomStream(obj.SimulationOptions.ScenarioSeed,3);
                radiusStream=offlineRandomStream(obj.SimulationOptions.ScenarioSeed,4);
                typeStream=offlineRandomStream(obj.SimulationOptions.ScenarioSeed,5);
                directionStream=offlineRandomStream(obj.SimulationOptions.ScenarioSeed,6);
                channels = randperm(channelStream,20,sourceCount);
                radial = cfg.TargetRadius * sqrt(rand(radialStream,sourceCount,1));
                angle = 360 * rand(angleStream,sourceCount,1);
                positions = [radial.*cosd(angle), radial.*sind(angle)];
                radii = cfg.ReceiveMin + ...
                    (cfg.ReceiveMax-cfg.ReceiveMin) * rand(radiusStream,sourceCount,1);
                directional = rand(typeStream,sourceCount,1) < 0.55;
                directions = 360 * rand(directionStream,sourceCount,1);
            else
                channels = scenario.Channels(:).';
                positions = scenario.Positions;
                radii = scenario.Radii(:);
                directional = scenario.Directional(:);
                directions = scenario.Directions(:);
            end

            obj.SourcePosition = nan(20, 2);
            obj.SourceRadius = nan(20, 1);
            obj.SourceExists = false(20, 1);
            obj.SourceDirectional = false(20, 1);
            obj.SourceDirection = nan(20, 1);
            obj.SourcePosition(channels, :) = positions;
            obj.SourceRadius(channels) = radii;
            obj.SourceExists(channels) = true;
            obj.SourceDirectional(channels) = directional;
            obj.SourceDirection(channels) = directions;
            obj.Robot = struct(Position=[0,0], Channel=1, VirtualTime=0, ...
                Distance=0, MeasureCount=0, ClearCount=0, FailedClearCount=0, ...
                OpportunisticCount=0, OpportunisticFailureCount=0, ...
                FallbackClearCount=0, Path=[0,0]);
        end

        function response = measure(obj, point, channel, cfg)
            obj.moveTo(point, cfg.Speed);
            obj.Robot.VirtualTime = obj.Robot.VirtualTime + ...
                double(channel ~= obj.Robot.Channel) + 5;
            obj.Robot.Channel = channel;
            obj.Robot.MeasureCount = obj.Robot.MeasureCount + 1;

            if ~obj.SourceExists(channel)
                response = struct(Type="no_signal", Bearing=nan);
                return
            end
            delta = point-obj.SourcePosition(channel, :);
            distance = norm(delta);
            covered = distance <= obj.SourceRadius(channel);
            if obj.SourceDirectional(channel)
                direction = [cosd(obj.SourceDirection(channel)), ...
                    sind(obj.SourceDirection(channel))];
                covered = covered && dot(direction, delta) >= -1e-10;
            end
            if ~covered
                response = struct(Type="no_signal", Bearing=nan);
            elseif distance <= 5
                response = struct(Type="near", Bearing=nan);
            else
                exact = atan2d(obj.SourcePosition(channel,2)-point(2), ...
                    obj.SourcePosition(channel,1)-point(1));
                bearing=offlineBearingObservation(exact,point,channel,cfg, ...
                    obj.SimulationOptions,obj.Robot.MeasureCount, ...
                    obj.BearingNoiseStream,obj.ChannelBearingBias);
                response = struct(Type="direction", Bearing=bearing);
            end
        end

        function success = clear(obj, point, channel, cfg)
            obj.moveTo(point, cfg.Speed);
            success = obj.SourceExists(channel) && ...
                norm(point-obj.SourcePosition(channel,:)) <= 20;
            if success
                obj.Robot.VirtualTime = obj.Robot.VirtualTime + 5;
                obj.Robot.ClearCount = obj.Robot.ClearCount + 1;
            else
                obj.Robot.VirtualTime = obj.Robot.VirtualTime + 3;
                obj.Robot.FailedClearCount = obj.Robot.FailedClearCount + 1;
            end
        end
    end

    methods (Access=private)
        function moveTo(obj, point, speed)
            distance = norm(point-obj.Robot.Position);
            obj.Robot.Distance = obj.Robot.Distance + distance;
            obj.Robot.VirtualTime = obj.Robot.VirtualTime + distance/speed;
            obj.Robot.Position = point;
            if distance > 1e-10
                obj.Robot.Path(end+1, :) = point;
            end
        end

    end
end
