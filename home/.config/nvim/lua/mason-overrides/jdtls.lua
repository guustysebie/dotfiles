-- The upstream registry downloads jdtls from download.eclipse.org/jdtls/snapshots/, but eclipse deletes old
-- snapshots so the install breaks with a 404 until the registry is bumped again.
-- The milestone (release) builds are kept, so download from there instead.
-- To update: pick a version and its build timestamp from https://download.eclipse.org/jdtls/milestones/
local VERSION = 'v1.64.0'
local BUILD = '202612071418'

local url = 'https://download.eclipse.org/jdtls/milestones/{{ version | strip_prefix "v" }}/jdt-language-server-{{ version | strip_prefix "v" }}-'
    .. BUILD .. '.tar.gz'

local function download(target, config)
    return {
        target = target,
        files = {
            ['jdtls.tar.gz'] = url,
            ['lombok.jar'] = 'https://projectlombok.org/downloads/lombok.jar',
        },
        config = config,
    }
end

return {
    name = 'jdtls',
    description = 'Java language server.',
    homepage = 'https://github.com/eclipse/eclipse.jdt.ls',
    licenses = { 'EPL-2.0' },
    languages = { 'Java' },
    categories = { 'LSP' },
    source = {
        id = 'pkg:generic/eclipse/eclipse.jdt.ls@' .. VERSION,
        download = {
            download({ 'darwin_x64', 'darwin_arm64' }, 'config_mac/'),
            download('linux', 'config_linux/'),
            download('win', 'config_win/'),
        },
    },
    bin = {
        jdtls = 'python:bin/jdtls',
    },
    share = {
        ['jdtls/lombok.jar'] = 'lombok.jar',
        ['jdtls/plugins/'] = 'plugins/',
    },
}
