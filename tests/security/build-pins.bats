#!/usr/bin/env bats

setup() {
	cd "$BATS_TEST_DIRNAME/../.."
}

@test "the WordPress image does not download floating artifacts" {
	run grep -nE 'releases/latest|gh-pages|^ADD ' .docker/wordpress/Dockerfile
	[ "${status}" -eq 1 ]
}

@test "images copied into the WordPress image are pinned by digest" {
	local dockerfile=.docker/wordpress/Dockerfile source
	local pinned='[^ ]+:[^ @]+@sha256:[a-f0-9]{64}'
	run sed -nE 's/^COPY --from=([^ ]+) .*/\1/p' "${dockerfile}"
	[ "${status}" -eq 0 ]
	[ -n "${output}" ]
	while read -r source; do
		# Either the image itself, or a stage that starts from a pinned image.
		[[ "${source}" =~ ^${pinned}$ ]] || grep -qE "^FROM ${pinned} AS ${source}$" "${dockerfile}" || {
			echo "not pinned by digest: ${source}"
			return 1
		}
	done <<< "${output}"
}

@test "WP-CLI is downloaded from a release and verified" {
	grep -qE 'curl -fsSL https://github.com/wp-cli/wp-cli/releases/download/v[0-9.]+/wp-cli-[0-9.]+\.phar' .docker/wordpress/Dockerfile
	grep -qE 'sha512sum -c' .docker/wordpress/Dockerfile
}

@test "nginx and MariaDB images are pinned" {
	grep -qE '^    image: nginx:[0-9.]+@sha256:[a-f0-9]{64}$' common-services.yml
	grep -qE '^FROM mariadb:[0-9.]+@sha256:[a-f0-9]{64}$' .docker/mariadb/Dockerfile
}

@test "workflow actions are pinned by commit" {
	run grep -hnE '^\s*-?\s*uses: ' .github/workflows/*.yml
	[ "${status}" -eq 0 ]
	run grep -hE '^\s*-?\s*uses: ' .github/workflows/*.yml
	! printf '%s\n' "${output}" | grep -vE 'uses: [^@]+@[a-f0-9]{40} # v?[0-9]+\.[0-9]+\.[0-9]+$'
}
