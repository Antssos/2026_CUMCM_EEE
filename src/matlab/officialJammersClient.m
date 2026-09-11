classdef officialJammersClient < handle
    %OFFICIALJAMMERSCLIENT 问题3/4官方演练的本机HTTP客户端。

    properties
        HasGroundTruth = false
        SourcePosition = nan(20,2)
        SourceRadius = nan(20,1)
        SourceExists = false(20,1)
        SourceDirectional = false(20,1)
        SourceDirection = nan(20,1)
        Robot
        History = struct("path",{},"request",{},"http_status",{}, ...
            "response",{},"error",{})
        RemainingRealDurationS = nan
        Entered = false
        Closed = false
        BaseUrl
    end

    properties (Access=private)
        RobotId
        Prefix
        Sequence = 0
        Options
    end

    methods
        function obj = officialJammersClient(robotId, baseUrl)
            if nargin < 2, baseUrl = "http://127.0.0.1:2026"; end
            robotId = string(robotId);
            if strlength(robotId) == 0 || ...
                    isempty(regexp(robotId, "^[A-Za-z0-9_-]+$", "once"))
                error("officialJammersClient:InvalidRobotId", ...
                    "队号只能包含字母、数字、下划线和连字符。");
            end
            baseUrl = string(baseUrl);
            if isempty(regexp(baseUrl, ...
                    "^http://127[.]0[.]0[.]1:[0-9]+$", "once"))
                error("officialJammersClient:InvalidEndpoint", ...
                    "只允许数值回环地址 http://127.0.0.1:端口。");
            end
            obj.RobotId = robotId;
            obj.BaseUrl = baseUrl;
            obj.Prefix = erase(string(java.util.UUID.randomUUID), "-");
            obj.Options = weboptions("MediaType", "application/json", ...
                "ContentType", "json", "Timeout", 10);
            obj.Robot = struct(Position=[0,0], Channel=1, VirtualTime=0, ...
                Distance=0, MeasureCount=0, ClearCount=0, ...
                FailedClearCount=0, OpportunisticCount=0, ...
                LocalizationCount=0, OpportunisticFailureCount=0, ...
                FallbackClearCount=0, Path=[0,0]);
        end

        function response = enter(obj)
            body = obj.call("/enter", [], []);
            obj.Entered = true;
            obj.Robot.Position = [0,0];
            obj.Robot.Channel = 1;
            obj.Robot.VirtualTime = body.virtual_time_s;
            obj.RemainingRealDurationS = body.remaining_real_duration_s;
            response = body;
        end

        function response = measure(obj, point, channel, ~)
            body = obj.call("/measure", point, channel);
            obj.moveRobot(point);
            obj.Robot.Channel = channel;
            obj.Robot.VirtualTime = body.virtual_time_s;
            obj.Robot.MeasureCount = obj.Robot.MeasureCount+1;
            kind = string(body.measure_result);
            if kind == "direction"
                response = struct(Type=kind, Bearing=double(body.svd_deg));
            else
                response = struct(Type=kind, Bearing=nan);
            end
        end

        function success = clear(obj, point, channel, ~)
            body = obj.call("/clear", point, channel);
            obj.moveRobot(point);
            obj.Robot.VirtualTime = body.virtual_time_s;
            success = string(body.clear_result) == "success";
            if success
                obj.Robot.ClearCount = obj.Robot.ClearCount+1;
            else
                obj.Robot.FailedClearCount = obj.Robot.FailedClearCount+1;
            end
        end

        function response = exit(obj)
            if obj.Closed
                response = struct(accepted=true, ...
                    virtual_time_s=obj.Robot.VirtualTime, ...
                    exit_reason="already_closed");
                return
            end
            response = obj.call("/exit", [], []);
            obj.Robot.VirtualTime = response.virtual_time_s;
            obj.Closed = true;
        end

        function history = redactedHistory(obj)
            history = obj.History;
            for k = 1:numel(history)
                if isfield(history(k).request, "robot_id")
                    history(k).request.robot_id = "<redacted>";
                end
            end
        end
    end

    methods (Access=private)
        function body = call(obj, path, point, channel)
            obj.Sequence = obj.Sequence+1;
            requestId = obj.Prefix+"-"+string(obj.Sequence);
            payload = struct(arena_id="default", ...
                robot_id=obj.RobotId, request_id=requestId);
            if ~isempty(point)
                payload.position = struct(x=double(point(1)), ...
                    y=double(point(2)));
                payload.channel = double(channel);
            end

            lastException = [];
            for attempt = 1:3
                try
                    body = webwrite(obj.BaseUrl+path, ...
                        payload, obj.Options);
                catch exception
                    lastException = exception;
                    if attempt == 3
                        obj.appendEvent(path, payload, nan, struct(), ...
                            string(exception.message));
                    end
                    continue
                end
                obj.appendEvent(path, payload, 200, body, "");
                if ~isfield(body, "accepted") || body.accepted ~= true
                    error("officialJammersClient:Rejected", ...
                        "接口拒绝动作 %s：%s", path, jsonencode(body));
                end
                return
            end
            error("officialJammersClient:TransportFailure", ...
                "本机接口调用失败 %s：%s", path, lastException.message);
        end

        function appendEvent(obj, path, payload, status, body, errorText)
            obj.History(end+1) = struct(path=path, request=payload, ...
                http_status=status, response=body, error=errorText);
        end

        function moveRobot(obj, point)
            distance = norm(double(point)-obj.Robot.Position);
            obj.Robot.Distance = obj.Robot.Distance+distance;
            obj.Robot.Position = double(point);
            if distance > 1e-10
                obj.Robot.Path(end+1,:) = double(point);
            end
        end
    end
end
