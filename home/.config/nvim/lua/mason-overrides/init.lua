-- Local mason registry with package specs that override the ones of mason-org/mason-registry
-- (registered first in mason.setup(), so a package defined here wins).
-- Maps the package name to the module with its spec, same format as the registry's package.yaml.
return {
    jdtls = 'mason-overrides.jdtls',
}
