function run_part(part, parts)
%RUN_PART One part of all tests, with the real USRP add-ons installed next to the simulated radios.
root = fileparts(fileparts(fileparts(mfilename('fullpath')))); cd(fullfile(root, 'program', 'tests'));
real = which('findsdru'); fprintf('real add-on: %s\n', real);
assert(contains(real, 'SupportPackages'), 'The real add-ons are not installed.');
all = testsuite(pwd); mine = all(part:parts:end);
r = run(testrunner('textoutput'), mine);
fprintf('PART %d of %d on R%s: %d of all %d tests, %d passed, %d failed, %d incomplete\n', part, parts, version('-release'), ...
    numel(r), numel(all), nnz([r.Passed]), nnz([r.Failed]), nnz([r.Incomplete]));
assertSuccess(r);
end
