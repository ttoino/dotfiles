complete -c update-projects -s h -l help -d 'Show help'
complete -c update-projects -l compact -d 'Turn full clones into blobless ones in place' -r -a '(__fish_complete_directories)'
