classdef runModeSelectionTest < matlab.unittest.TestCase
    methods (TestClassSetup)
        function addSource(testCase)
            root=fileparts(fileparts(fileparts(mfilename("fullpath"))));
            testCase.applyFixture(matlab.unittest.fixtures.PathFixture( ...
                fullfile(root,"src","matlab")));
            testCase.applyFixture(matlab.unittest.fixtures.PathFixture( ...
                fullfile(root,"simulation","offline")));
        end
    end

    methods (Test)
        function q3OfflineSimulatorRunsFormalAlgorithm(testCase)
            cfg=runModeSelectionTest.config();
            simulator=problem3OfflineSimulator(20260911,1,cfg);

            result=problem3AllDirection("","",20260911,1,simulator);

            testCase.verifyTrue(result.GroundTruthAvailable);
            testCase.verifyEqual(result.ClearedCount,1);
        end

        function q4OfflineSimulatorRunsFormalAlgorithm(testCase)
            cfg=runModeSelectionTest.config();
            simulator=problem4OfflineSimulator(20260911,1,cfg);

            result=problem4MixedDirection("","",20260911,1,[],simulator);

            testCase.verifyTrue(result.GroundTruthAvailable);
            testCase.verifyEqual(result.ClearedCount,1);
        end

        function q3AutomationDefaultsToOnlineMode(testCase)
            root=fileparts(fileparts(fileparts(mfilename("fullpath"))));
            entry=fileread(fullfile(root,"simulation","automation","Q3.m"));

            testCase.verifySubstring(entry,"offlineSet = 0");
            testCase.verifySubstring(entry,'fullfile(projectRoot,"simulation","offline")');
        end

        function q4AutomationDefaultsToOnlineMode(testCase)
            root=fileparts(fileparts(fileparts(mfilename("fullpath"))));
            entry=fileread(fullfile(root,"simulation","automation","Q4.m"));

            testCase.verifySubstring(entry,"offlineSet = 0");
            testCase.verifySubstring(entry,'fullfile(projectRoot,"simulation","offline")');
        end
    end

    methods (Static,Access=private)
        function cfg=config()
            cfg=struct(TargetRadius=1800,ReceiveMin=1000,ReceiveMax=1500, ...
                BearingError=1,Speed=5);
        end
    end
end
