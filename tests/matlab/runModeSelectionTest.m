classdef runModeSelectionTest < matlab.unittest.TestCase
    methods (TestClassSetup)
        function addSource(testCase)
            root=fileparts(fileparts(fileparts(mfilename("fullpath"))));
            testCase.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(root,"src","matlab")));
        end
    end

    methods (Test)
        function q3OfflineUsesLocalSimulator(testCase)
            [result,runDirectory]=runQ3(1,"","",20260911,1);
            testCase.verifyTrue(result.GroundTruthAvailable);
            testCase.verifyEqual(result.ClearedCount,1);
            testCase.verifyEqual(runDirectory,"");
        end

        function q4OfflineUsesLocalSimulator(testCase)
            [result,runDirectory]=runQ4(1,"","",20260911,1);
            testCase.verifyTrue(result.GroundTruthAvailable);
            testCase.verifyEqual(result.ClearedCount,1);
            testCase.verifyEqual(runDirectory,"");
        end

        function q3RejectsUnknownMode(testCase)
            testCase.verifyError(@()runQ3(2),"runQ3:InvalidOfflineSet");
        end

        function q4RejectsUnknownMode(testCase)
            testCase.verifyError(@()runQ4(-1),"runQ4:InvalidOfflineSet");
        end
    end
end
