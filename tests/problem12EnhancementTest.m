classdef problem12EnhancementTest < matlab.unittest.TestCase
    methods (TestClassSetup)
        function addSourceFolder(testCase)
            root = fileparts(fileparts(fileparts(mfilename("fullpath"))));
            testCase.applyFixture(matlab.unittest.fixtures.PathFixture( ...
                fullfile(root,"src","matlab")));
        end
    end

    methods (Test)
        function problem1ReturnsDiameterCircleCoverage(testCase)
            points = [-600,0; 900,-400; 0,1000];
            target = [300,400];
            bearings = atan2d(target(2)-points(:,2),target(1)-points(:,1));

            result = problem1Localization(points,bearings,1);

            testCase.verifyEqual(result.status,"bounded");
            testCase.verifyEqual(result.circleRadius,result.diameter/2,AbsTol=1e-12);
            testCase.verifyTrue(result.diameterCircleCovers);
            testCase.verifyGreaterThanOrEqual(result.maximumCircleExcess,0);
            testCase.verifyFalse(isfield(result,"mecRadius"));
        end

        function problem1FiveObservationPentagonIsConcreteCounterexample(testCase)
            source = [0,0];
            receptionRadius = 1200;
            points = [ ...
                 909.588867522244,   680.854995255145; ...
                -366.453161930875,  1075.466183845470; ...
               -1136.069376880390,   -16.180339887499; ...
                -335.676326559122, -1085.466183845470; ...
                 928.609997848147,  -654.674655367646];
            measuredBearings = [217;289;1;73;145];
            trueBearings = mod(atan2d(source(2)-points(:,2), ...
                source(1)-points(:,1)),360);
            bearingErrors = mod(measuredBearings-trueBearings+180,360)-180;
            sourceDistances = hypot(points(:,1)-source(1),points(:,2)-source(2));

            result = problem1Localization(points,measuredBearings,1);

            testCase.verifyEqual(result.status,"bounded");
            testCase.verifyEqual(size(result.vertices,1),5);
            testCase.verifyLessThanOrEqual(max(abs(bearingErrors)),1);
            testCase.verifyLessThanOrEqual(max(sourceDistances),receptionRadius);
            testCase.verifyGreaterThan(min(sourceDistances),5);
            testCase.verifyEqual(result.diameter,38.0422606518064,AbsTol=2e-9);
            testCase.verifyEqual(result.circleRadius,19.0211303259032,AbsTol=2e-9);
            testCase.verifyFalse(result.diameterCircleCovers);
            testCase.verifyEqual(result.maximumCircleExcess,6.24142301149748,AbsTol=2e-9);
        end
    end
end
