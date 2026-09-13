classdef sourceCountUpperBoundTest < matlab.unittest.TestCase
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
        function q3UsesSixteenSourceUpperBoundCertificate(testCase)
            result=problem3AllDirection("","",260911002,16);

            testCase.verifyEqual(result.ClearedCount,16);
            testCase.verifyTrue(result.MaxSourceCountReached);
            testCase.verifyEqual(result.CompletionReason,"source_count_upper_bound");
            testCase.verifyTrue(result.CompletionCertified);
            testCase.verifyEqual(result.FailedOpticalAttemptCount, ...
                result.Robot.FailedClearCount);
            testCase.verifyGreaterThan(result.FailedOpticalAttemptCount,0);
        end

        function q4UsesSixteenSourceUpperBoundCertificate(testCase)
            result=problem4MixedDirection("","",260911002,16);

            testCase.verifyEqual(result.ClearedCount,16);
            testCase.verifyTrue(result.MaxSourceCountReached);
            testCase.verifyTrue(result.MaxSourceCountDiscovered);
            testCase.verifyEqual(result.CompletionReason,"source_count_upper_bound");
            testCase.verifyTrue(result.CompletionCertified);
            testCase.verifyGreaterThan(result.RemainingCoverageCells,0);
        end

        function q3DoesNotStopEarlyBelowUpperBound(testCase)
            result=problem3AllDirection("","",260911002,15);

            testCase.verifyEqual(result.ClearedCount,15);
            testCase.verifyFalse(result.MaxSourceCountReached);
            testCase.verifyNotEqual(result.CompletionReason,"source_count_upper_bound");
            testCase.verifyTrue(result.CompletionCertified);
        end

        function q4DoesNotStopEarlyBelowUpperBound(testCase)
            result=problem4MixedDirection("","",260911002,15);

            testCase.verifyEqual(result.ClearedCount,15);
            testCase.verifyFalse(result.MaxSourceCountReached);
            testCase.verifyFalse(result.MaxSourceCountDiscovered);
            testCase.verifyNotEqual(result.CompletionReason,"source_count_upper_bound");
            testCase.verifyTrue(result.CompletionCertified);
        end
    end
end
