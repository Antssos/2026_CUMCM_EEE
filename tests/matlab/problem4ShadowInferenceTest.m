classdef problem4ShadowInferenceTest < matlab.unittest.TestCase
    properties (TestParameter)
        regressionCase = struct( ...
            seed260911010=struct(Seed=260911010,SourceCount=11), ...
            seed260911024=struct(Seed=260911024,SourceCount=13), ...
            seed260911085=struct(Seed=260911085,SourceCount=11), ...
            seed260911343=struct(Seed=260911343,SourceCount=14), ...
            seed260911492=struct(Seed=260911492,SourceCount=10))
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
        function shadowCertificateUsesProbeMinusSourceDirection(testCase)
            sourceRegion=[-1,-1;1,-1;1,1;-1,1];
            branch=struct(Lo=deg2rad(-1),Hi=deg2rad(1),Polygon=sourceRegion);

            eastIsShadow=q4JointFeasibleSet("shadow",[100,0],branch);
            westIsShadow=q4JointFeasibleSet("shadow",[-100,0],branch);

            testCase.verifyFalse(eastIsShadow);
            testCase.verifyTrue(westIsShadow);
        end

        function omnidirectionalSourceIsNotDirectionCertified(testCase)
            scenario=struct(Channels=1,Positions=[1700,0],Radii=1000, ...
                Directional=false,Directions=0);

            result=problem4MixedDirection("","",260911,1,scenario);

            testCase.verifyEqual(result.ClearedCount,1);
            testCase.verifyFalse(result.States(1).DirectedCertified);
        end

        function historicalFailureClearsEverySource(testCase,regressionCase)
            result=problem4MixedDirection("","", ...
                regressionCase.Seed,regressionCase.SourceCount);

            testCase.verifyEqual(result.ClearedCount,regressionCase.SourceCount);
            testCase.verifyEqual(result.UnresolvedCount,0);
            testCase.verifyEqual(result.ClearRate,1,AbsTol=1e-12);
            testCase.verifyTrue(result.CompletionCertified);
            testCase.verifyTrue(result.ContinuousDirectionCoverage);
            testCase.verifyTrue(result.SafeContainmentPassed);
        end
    end
end
