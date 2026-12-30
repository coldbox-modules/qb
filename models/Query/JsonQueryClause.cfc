/**
 * Builds JSON query definitions for a QueryBuilder without retaining builder
 * state between calls.
 */
component {

    /**
     * Creates a grammar-aware JSON scalar path expression.
     */
    public struct function jsonPath(
        required QueryBuilder builder,
        required string column,
        array path = [],
        string alias = ""
    ) {
        var parsedColumn = trim( arguments.column );
        var parsedAlias = arguments.alias;

        if ( arguments.builder.hasDelimitedIdentifier( parsedColumn ) ) {
            var parsed = arguments.builder
                .getGrammar()
                .getIdentifierParser()
                .parseAlias( parsedColumn, false );
            parsedColumn = parsed.name;
            if ( len( parsed.alias ) ) {
                parsedAlias = parsed.alias;
            }
        } else {
            var aliasMatch = reFindNoCase(
                "(.*)(?:\sAS\s)(.*)",
                parsedColumn,
                1,
                true
            );
            if ( aliasMatch.pos.len() >= 3 && aliasMatch.pos[ 1 ] > 0 ) {
                parsedAlias = trim( mid( parsedColumn, aliasMatch.pos[ 3 ], aliasMatch.len[ 3 ] ) );
                parsedColumn = trim( mid( parsedColumn, aliasMatch.pos[ 2 ], aliasMatch.len[ 2 ] ) );
            }
        }

        var pathStart = arguments.builder.getJsonPathStart( parsedColumn );
        var normalizedPath = [];
        if ( pathStart > 0 ) {
            if ( !arguments.path.isEmpty() ) {
                throw(
                    type = "QBInvalidJsonPath",
                    message = "JSON paths cannot combine arrow syntax with an explicit path array."
                );
            }
            var arrowParts = listToArray(
                mid( parsedColumn, pathStart + 2, len( parsedColumn ) ),
                "->",
                false,
                true
            );
            parsedColumn = trim( left( parsedColumn, pathStart - 1 ) );
            for ( var segment in arrowParts ) {
                normalizedPath.append( normalizeJsonPathSegment( segment ) );
            }
        } else {
            for ( var segment in arguments.path ) {
                normalizedPath.append( segment );
            }
        }
        arguments.path = normalizedPath;

        var definition = {
            type: "jsonPath",
            value: { column: arguments.builder.applyColumnFormatter( parsedColumn ), path: arguments.path }
        };
        if ( len( parsedAlias ) ) {
            definition.alias = parsedAlias;
        }
        return definition;
    }

    /**
     * Adds a normalized JSON containment predicate.
     */
    public QueryBuilder function whereJsonContains(
        required QueryBuilder builder,
        required string column,
        array path = [],
        required struct valueDefinition,
        string combinator = "and",
        boolean negate = false
    ) {
        var containsPath = jsonPath( builder = arguments.builder, column = arguments.column, path = arguments.path );
        containsPath.value.nullValue = arguments.valueDefinition.isNull;
        var binding = {};
        if ( arguments.valueDefinition.isNull ) {
            var preparedNullValue = arguments.builder.getGrammar().prepareJsonContainsBinding();
            binding = isNull( preparedNullValue )
             ? arguments.builder.getUtils().extractBinding( grammar = arguments.builder.getGrammar() )
             : arguments.builder.getUtils().extractBinding( preparedNullValue, arguments.builder.getGrammar() );
        } else {
            binding = arguments.builder
                .getUtils()
                .extractBinding(
                    arguments.builder.getGrammar().prepareJsonContainsBinding( arguments.valueDefinition.value ),
                    arguments.builder.getGrammar()
                );
        }

        arguments.builder
            .getWheres()
            .append( {
                type: "jsonContains",
                path: containsPath,
                combinator: arguments.combinator,
                negate: arguments.negate
            } );
        arguments.builder.addPreparedBindings( binding, "where" );
        return arguments.builder;
    }

    /**
     * Adds a JSON path existence predicate.
     */
    public QueryBuilder function whereJsonExists(
        required QueryBuilder builder,
        required string column,
        array path = [],
        string combinator = "and",
        boolean negate = false
    ) {
        arguments.builder
            .getWheres()
            .append( {
                type: "jsonExists",
                path: jsonPath( builder = arguments.builder, column = arguments.column, path = arguments.path ),
                combinator: arguments.combinator,
                negate: arguments.negate
            } );
        return arguments.builder;
    }

    /**
     * Adds a normalized JSON array length predicate.
     */
    public QueryBuilder function whereJsonLength(
        required QueryBuilder builder,
        required string column,
        array path = [],
        required any operator,
        required struct valueDefinition,
        string combinator = "and"
    ) {
        var binding = arguments.valueDefinition.isNull
         ? arguments.builder.getUtils().extractBinding( grammar = arguments.builder.getGrammar() )
         : arguments.builder
            .getUtils()
            .extractBinding( arguments.valueDefinition.value, arguments.builder.getGrammar() );
        arguments.builder
            .getWheres()
            .append( {
                type: "jsonLength",
                path: jsonPath( builder = arguments.builder, column = arguments.column, path = arguments.path ),
                operator: arguments.operator,
                combinator: arguments.combinator
            } );
        arguments.builder.addPreparedBindings( binding, "where" );
        return arguments.builder;
    }

    /**
     * Normalizes an arrow-syntax JSON path segment for grammar compilation.
     * Numeric shortcut segments are converted to numbers so grammars can
     * distinguish JSON array indexes from object keys. Explicit path segments
     * preserve their CFML types and do not pass through this function.
     *
     * @segment The shortcut JSON object key or array index to normalize.
     *
     * @return The trimmed object key or numeric array index.
     */
    private any function normalizeJsonPathSegment( required any segment ) {
        var normalized = trim( arguments.segment );
        return reFind( "^-?\d+$", normalized ) ? val( normalized ) : normalized;
    }

}
