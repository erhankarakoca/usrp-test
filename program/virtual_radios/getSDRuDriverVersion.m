function v = getSDRuDriverVersion
%GETSDRUDRIVERVERSION Virtual stand-in with the driver that belongs to this release.
v = '4.9.0.0-virtual'; if isMATLABReleaseOlderThan('R2026b'), v = '4.6.0.0-virtual'; end
end
