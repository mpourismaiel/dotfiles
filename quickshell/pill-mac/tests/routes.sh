#!/bin/sh
set -eu
. "$(dirname "$0")/lib.sh"
live 180
hs -c "pill.routeTests={};pill.testRoutes=dofile([[$PWD/hammerspoon/routes.lua]])(hs,dofile([[$PWD/hammerspoon/local.lua]]),pill.jobs,function() error('unexpected navigation') end)"
for label in ${WORKSPACES:-Personal Work}; do
    hs -c "assert(pill.testRoutes('$label','https://example.org/route-check',true,function(ok) pill.routeTests['$label']=ok end))"
    sleep 1
    hs -c "assert(pill.routeTests['$label']);print('Dry run OK: $label')"
done
hs -c 'assert(not pill.testRoutes("Personal","javascript:alert(1)",true));pill.testRoutes=nil'
