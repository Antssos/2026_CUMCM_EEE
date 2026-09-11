classdef problem3OfflineSimulator < handle
    %PROBLEM3OFFLINESIMULATOR 问题3离线环境与接口响应模拟。

    properties
        HasGroundTruth = true
        SourcePosition
        SourceRadius
        SourceExists
        Robot
    end

    methods
        function obj = problem3OfflineSimulator(seed, sourceCount, cfg)
            rng(seed, "twister");
            channels = randperm(20, sourceCount);
            radial = cfg.TargetRadius * sqrt(rand(sourceCount, 1));
            angle = 360 * rand(sourceCount, 1);

            obj.SourcePosition = nan(20, 2);
            obj.SourceRadius = nan(20, 1);
            obj.SourceExists = false(20, 1);
            obj.SourcePosition(channels, :) = ...
                [radial.*cosd(angle), radial.*sind(angle)];
            obj.SourceRadius(channels) = cfg.ReceiveMin + ...
                (cfg.ReceiveMax-cfg.ReceiveMin) * rand(sourceCount, 1);
            obj.SourceExists(channels) = true;
            obj.Robot = struct(Position=[0,0], Channel=1, VirtualTime=0, ...
                Distance=0, MeasureCount=0, ClearCount=0, FailedClearCount=0, ...
                OpportunisticCount=0, LocalizationCount=0, Path=[0,0]);
        end

        function response = measure(obj, point, channel, cfg)
            obj.moveTo(point, cfg.Speed);
            obj.Robot.VirtualTime = obj.Robot.VirtualTime + ...
                double(channel ~= obj.Robot.Channel) + 5;
            obj.Robot.Channel = channel;
            obj.Robot.MeasureCount = obj.Robot.MeasureCount + 1;

            distance = norm(point-obj.SourcePosition(channel, :));
            if ~obj.SourceExists(channel) || distance > obj.SourceRadius(channel)
                response = struct(Type="no_signal", Bearing=nan);
            elseif distance <= 5
                response = struct(Type="near", Bearing=nan);
            else
                exact = atan2d(obj.SourcePosition(channel,2)-point(2), ...
                    obj.SourcePosition(channel,1)-point(1));
                response = struct(Type="direction", Bearing=mod( ...
                    exact+obj.fixedBearingError(point,channel), 360));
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

        function errorDeg = fixedBearingError(~, point, channel)
            value = sin(point(1)*0.0129898 + point(2)*0.078233 + ...
                channel*3.117) * 43758.5453;
            errorDeg = 2*(value-floor(value))-1;
        end
    end
end
