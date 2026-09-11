classdef offlineSimulatorRandomizationTest < matlab.unittest.TestCase
    properties (TestParameter)
        errorMode={"fixed_hash","iid_uniform","channel_bias", ...
            "boundary_alternating"}
    end

    methods (TestClassSetup)
        function addSourceFolder(testCase)
            root=fileparts(fileparts(fileparts(mfilename("fullpath"))));
            testCase.applyFixture(matlab.unittest.fixtures.PathFixture( ...
                fullfile(root,"src","matlab")));
            testCase.applyFixture(matlab.unittest.fixtures.PathFixture( ...
                fullfile(root,"simulation","offline")));
        end
    end

    methods (Test)
        function constructorsPreserveGlobalRandomState(testCase)
            cfg=offlineSimulatorRandomizationTest.config();
            rng(941,"twister");
            expected=rng;

            problem3OfflineSimulator(17,5,cfg);
            problem4OfflineSimulator(17,5,cfg);

            testCase.verifyEqual(rng,expected);
        end

        function noiseSeedDoesNotChangeScenario(testCase)
            cfg=offlineSimulatorRandomizationTest.config();
            first=problem4OfflineSimulator(41,8,cfg,[],struct(NoiseSeed=101));
            second=problem4OfflineSimulator(41,8,cfg,[],struct(NoiseSeed=102));

            testCase.verifyEqual(first.SourceExists,second.SourceExists);
            testCase.verifyEqual(first.SourcePosition,second.SourcePosition);
            testCase.verifyEqual(first.SourceRadius,second.SourceRadius);
            testCase.verifyEqual(first.SourceDirectional,second.SourceDirectional);
            testCase.verifyEqual(first.SourceDirection,second.SourceDirection);
        end

        function iidNoiseStreamReplaysExactly(testCase)
            cfg=offlineSimulatorRandomizationTest.config();
            scenario=offlineSimulatorRandomizationTest.scenario();
            options=struct(ErrorMode="iid_uniform",NoiseSeed=331);
            first=problem4OfflineSimulator(41,1,cfg,scenario,options);
            second=problem4OfflineSimulator(41,1,cfg,scenario,options);

            firstA=first.measure([100,0],1,cfg);
            firstB=first.measure([0,100],1,cfg);
            secondA=second.measure([100,0],1,cfg);
            secondB=second.measure([0,100],1,cfg);

            testCase.verifyEqual([firstA.Bearing,firstB.Bearing], ...
                [secondA.Bearing,secondB.Bearing],AbsTol=1e-12);
        end

        function configuredErrorIsBoundedAndCentidegreeQuantized(testCase,errorMode)
            cfg=offlineSimulatorRandomizationTest.config();
            scenario=offlineSimulatorRandomizationTest.scenario();
            options=struct(ErrorMode=string(errorMode),NoiseSeed=719);
            simulator=problem4OfflineSimulator(41,1,cfg,scenario,options);

            response=simulator.measure([100,0],1,cfg);
            errorDeg=mod(response.Bearing-180+180,360)-180;

            testCase.verifyLessThanOrEqual(abs(errorDeg),1+1e-12);
            testCase.verifyEqual(response.Bearing*100, ...
                round(response.Bearing*100),AbsTol=1e-10);
        end

        function quantizationCanBeDisabled(testCase)
            cfg=offlineSimulatorRandomizationTest.config();
            scenario=offlineSimulatorRandomizationTest.scenario();
            options=struct(ErrorMode="fixed_hash",NoiseSeed=719, ...
                QuantizeBearing=false);
            simulator=problem4OfflineSimulator(41,1,cfg,scenario,options);

            response=simulator.measure([100,0],1,cfg);
            centidegrees=response.Bearing*100;

            testCase.verifyGreaterThan(abs(centidegrees-round(centidegrees)),1e-6);
        end

        function invalidErrorModeIsRejected(testCase)
            cfg=offlineSimulatorRandomizationTest.config();

            action=@()problem3OfflineSimulator(17,1,cfg, ...
                struct(ErrorMode="unknown"));

            testCase.verifyError(action,"offlineSimulationOptions:InvalidErrorMode");
        end
    end

    methods (Static,Access=private)
        function cfg=config()
            cfg=struct(TargetRadius=1800,ReceiveMin=1000,ReceiveMax=1500, ...
                BearingError=1,Speed=5);
        end

        function value=scenario()
            value=struct(Channels=1,Positions=[0,0],Radii=1500, ...
                Directional=false,Directions=0);
        end
    end
end
