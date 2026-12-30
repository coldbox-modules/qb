/**
 * Parses qb identifier strings, never raw SQL. Keep delimiters until the
 * grammar renders each component so quoted names retain their spelling.
 */
component {

    public IdentifierParser function init( boolean allowBrackets = false, boolean allowBackticks = false ) {
        variables.closers = { """": """" };
        if ( arguments.allowBrackets ) {
            variables.closers[ "[" ] = "]";
        }
        if ( arguments.allowBackticks ) {
            variables.closers[ "`" ] = "`";
        }
        return this;
    }

    public boolean function isDelimited( required string value ) {
        return findOneOf( """[`", arguments.value ) == 1;
    }

    /**
     * Return a physical name without SQL delimiters for both DDL and lookups.
     */
    public string function resolve( required string value, required string fold ) {
        if ( findOneOf( """[`", arguments.value ) == 1 ) {
            return decode( arguments.value );
        }
        if ( left( arguments.value, 1 ) == "'" ) {
            validateLiteral( arguments.value );
        }
        switch ( arguments.fold ) {
            case "lower":
                // PostgreSQL in UTF-8 folds only ASCII capitals. A Unicode
                // lowercase conversion would resolve ÄBC to a different column.
                if ( reFind( "[^\x00-\x7F]", arguments.value ) ) {
                    var folded = "";
                    for ( var i = 1; i <= len( arguments.value ); i++ ) {
                        var character = mid( arguments.value, i, 1 );
                        var code = asc( character );
                        folded &= code >= 65 && code <= 90 ? chr( code + 32 ) : character;
                    }
                    return folded;
                }
                return lCase( arguments.value );
            case "upper":
                return uCase( arguments.value );
            default:
                return arguments.value;
        }
    }

    public void function validateLiteral( required string value ) {
        if ( reFind( "(^|[.,\s])'([^']|'')*'($|[.,\s])", maskDelimited( arguments.value ) ) ) {
            throw(
                type = "QBInvalidIdentifier",
                message = "Single quotes indicate a string literal. Use double quotes for an identifier or a bound expression for a literal."
            );
        }
    }

    public string function decode( required string value ) {
        if ( !isDelimited( arguments.value ) ) {
            return arguments.value;
        }
        if ( closingPosition( arguments.value, 1 ) != len( arguments.value ) || len( arguments.value ) == 2 ) {
            throw( type = "QBInvalidIdentifier", message = "Expected one non-empty delimited identifier." );
        }
        var closer = variables.closers[ left( arguments.value, 1 ) ];
        return replace(
            mid( arguments.value, 2, len( arguments.value ) - 2 ),
            closer & closer,
            closer,
            "all"
        );
    }

    private numeric function closingPosition( required string value, required numeric start ) {
        var opener = mid( arguments.value, arguments.start, 1 );
        if ( !structKeyExists( variables.closers, opener ) ) {
            throw(
                type = "QBInvalidIdentifier",
                message = "Unsupported identifier delimiter. Use double quotes for a portable identifier."
            );
        }
        var closer = variables.closers[ opener ];
        var position = find( closer, arguments.value, arguments.start + 1 );
        while ( position > 0 ) {
            if ( position == len( arguments.value ) || mid( arguments.value, position + 1, 1 ) != closer ) {
                return position;
            }
            position = find( closer, arguments.value, position + 2 );
        }
        throw( type = "QBInvalidIdentifier", message = "Missing closing identifier delimiter #closer#." );
    }

    /**
     * Hide punctuation inside delimited names while preserving character offsets.
     * Only the complex path needs this scan.
     */
    private string function maskDelimited( required string value ) {
        var position = findOneOf( """[`", arguments.value );
        if ( !position ) {
            return arguments.value;
        }
        var start = 1;
        var masked = "";
        while ( position > 0 ) {
            var closing = closingPosition( arguments.value, position );
            masked &= mid( arguments.value, start, position - start ) & repeatString( "x", closing - position + 1 );
            start = closing + 1;
            // Some runtimes clamp an offset past the end to the last character.
            position = start > len( arguments.value ) ? 0 : reFind( "[""\[`]", arguments.value, start );
        }
        return masked & mid( arguments.value, start, len( arguments.value ) );
    }

    public numeric function findOutside( required string value, required string delimiter, numeric start = 1 ) {
        return find( arguments.delimiter, maskDelimited( arguments.value ), arguments.start );
    }

    public array function split( required string value, required string delimiter, string masked ) {
        if ( !len( arguments.delimiter ) ) {
            throw( type = "QBInvalidIdentifier", message = "An identifier separator cannot be empty." );
        }
        if ( isNull( arguments.masked ) ) {
            arguments.masked = maskDelimited( arguments.value );
        }
        var parts = [];
        var start = 1;
        var position = find( arguments.delimiter, arguments.masked );
        while ( position > 0 ) {
            parts.append( mid( arguments.value, start, position - start ) );
            start = position + len( arguments.delimiter );
            position = find( arguments.delimiter, arguments.masked, start );
        }
        parts.append( mid( arguments.value, start, len( arguments.value ) ) );
        return parts;
    }

    public string function lastPart( required string value ) {
        return split( arguments.value, "." ).last();
    }

    /** Parse a qualified name and its optional alias using a single scan. */
    public struct function parseName( required string value ) {
        var text = trim( arguments.value );
        // Simple quoted words contain no separators. Skip masking, including
        // when only the alias is quoted to control a result column's case.
        var simple = reFindNoCase(
            "^((?:[\w$]+|""[\w$]+"")(?:\.(?:[\w$]+|""[\w$]+""))*)(?:\s+(?:AS\s+)?([\w$]+|""[\w$]+""))?$",
            text,
            1,
            true
        );
        if ( simple.pos[ 1 ] ) {
            return {
                parts: listToArray( left( text, simple.len[ 2 ] ), "." ),
                alias: simple.pos[ 3 ] ? mid( text, simple.pos[ 3 ], simple.len[ 3 ] ) : ""
            };
        }
        var masked = maskDelimited( text );
        var parsed = parseAlias( text, true, masked );
        parsed.parts = find( ".", parsed.name )
         ? split( parsed.name, ".", left( masked, len( parsed.name ) ) )
         : [ parsed.name ];
        return parsed;
    }

    public struct function parseAlias( required string value, boolean allowImplicit = true, string masked ) {
        var text = trim( arguments.value );
        if ( isNull( arguments.masked ) ) {
            arguments.masked = maskDelimited( text );
        }
        if ( find( "'", arguments.masked ) ) {
            validateLiteral( arguments.masked );
        }
        var separator = reFindNoCase(
            "\s+AS\s+",
            arguments.masked,
            1,
            true
        );
        if ( !separator.pos[ 1 ] && arguments.allowImplicit ) {
            separator = reFind(
                "\s+(?=[^.\s]+$)",
                arguments.masked,
                1,
                true
            );
            if ( separator.pos[ 1 ] && mid( arguments.masked, separator.pos[ 1 ] - 1, 1 ) == "." ) {
                return { name: text, alias: "" };
            }
        }
        if ( !separator.pos[ 1 ] ) {
            return { name: text, alias: "" };
        }
        return {
            name: left( text, separator.pos[ 1 ] - 1 ),
            alias: mid( text, separator.pos[ 1 ] + separator.len[ 1 ], len( text ) )
        };
    }

}
