# use nano instead of vi for editor stuff
set -x EDITOR nano

# use the Secretive (Secure Enclave) agent for ssh, git and anything else reading SSH_AUTH_SOCK
set -gx SSH_AUTH_SOCK $HOME/Library/Containers/com.maxgoedjen.Secretive.SecretAgent/Data/socket.ssh
