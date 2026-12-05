@{
    # Interactive listings and the installer write to the host on purpose.
    # The module file is UTF-8 without a BOM so it stays valid on Linux.
    Severity     = @('Error', 'Warning')
    ExcludeRules = @(
        'PSAvoidUsingWriteHost'
        'PSUseBOMForUnicodeEncodedFile'
    )
}
