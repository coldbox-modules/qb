component extends="qb.models.Grammars.BaseGrammar" singleton {

    variables.allowBackticks = true;

    public string function compileUpdate(
        required QueryBuilder query,
        required array columns,
        required struct updateMap
    ) {
        if ( !isNull( arguments.query.getOffsetValue() ) ) {
            throw( type = "UnsupportedOperation", message = "MySQL does not support OFFSET on UPDATE statements." );
        }

        var hasJoins = !arguments.query.getJoins().isEmpty();
        var hasRowSelection = !arguments.query.getOrders().isEmpty() || !isNull( arguments.query.getLimitValue() );
        if ( hasJoins && hasRowSelection ) {
            throw(
                type = "UnsupportedOperation",
                message = "MySQL does not support ORDER BY or LIMIT on multi-table UPDATE statements."
            );
        }

        var updateSql = super.compileUpdate( argumentCollection = arguments );
        if ( !hasJoins && !arguments.query.getOrders().isEmpty() ) {
            var limitClause = compileLimitValue( arguments.query, arguments.query.getLimitValue() );
            if ( limitClause != "" ) {
                updateSql = trim( left( updateSql, len( updateSql ) - len( limitClause ) ) );
            }
            updateSql = trim( "#updateSql# #compileOrders( arguments.query, arguments.query.getOrders() )# #limitClause#" );
        }

        return trim( compileCommonTables( arguments.query, arguments.query.getCommonTables() ) & " " & updateSql );
    }

    public string function compileWhereInBulkValues( required string sqlType ) {
        return "SELECT `value` FROM JSON_TABLE(?, '$[*]' COLUMNS(`value` #arguments.sqlType# PATH '$')) AS `qb_bulk_values`";
    }

    public string function resolveWhereInBulkSqlType( required string sqlType ) {
        var normalizedType = super.resolveWhereInBulkSqlType( arguments.sqlType );
        switch ( normalizedType ) {
            case "CHAR":
            case "NCHAR":
            case "VARCHAR":
            case "NVARCHAR":
            case "LONGVARCHAR":
            case "LONGNVARCHAR":
            case "CLOB":
            case "NCLOB":
                return "VARCHAR(4000)";
            case "TIMESTAMP":
                return "DATETIME(6)";
            case "BOOLEAN":
                return "TINYINT";
            default:
                return normalizedType;
        }
    }

    public string function compileJsonScalar( required struct jsonPath ) {
        return "JSON_UNQUOTE(JSON_EXTRACT(#wrapJsonColumn( arguments.jsonPath )#, '#buildJsonPath( arguments.jsonPath.path )#'))";
    }

    public string function compileJsonContains( required struct jsonPath ) {
        return "JSON_CONTAINS(#wrapJsonColumn( arguments.jsonPath )#, ?, '#buildJsonPath( arguments.jsonPath.path )#')";
    }

    public string function compileJsonExists( required struct jsonPath ) {
        return "IFNULL(JSON_CONTAINS_PATH(#wrapJsonColumn( arguments.jsonPath )#, 'one', '#buildJsonPath( arguments.jsonPath.path )#'), 0)";
    }

    public string function compileJsonLength( required struct jsonPath ) {
        return "JSON_LENGTH(#wrapJsonColumn( arguments.jsonPath )#, '#buildJsonPath( arguments.jsonPath.path )#')";
    }

    public any function prepareJsonContainsBinding( any value ) {
        return isNull( arguments.value ) ? "null" : serializeJSON( arguments.value );
    }

    private string function orderByRandom() {
        return "RAND()";
    }

    /**
     * Parses and wraps a value from the Builder for use in a sql statement.
     *
     * @table The value to parse and wrap.
     *
     * @return string
     */
    function wrapValue( required any value ) {
        if ( !getShouldWrapValues() ) {
            return arguments.value;
        }

        if ( value == "*" ) {
            return value;
        }

        var normalizedValue = toString( arguments.value );
        var quote = chr( 96 );
        if ( variables.nativeIdentifiers ) {
            if ( !findOneOf( """'`[]", normalizedValue ) ) {
                return "`#normalizedValue#`";
            }
            normalizedValue = variables.identifierParser.resolve( normalizedValue, variables.identifierFold );
        } else {
            if (
                len( normalizedValue ) >= 2 &&
                left( normalizedValue, 1 ) == """" &&
                right( normalizedValue, 1 ) == """"
            ) {
                normalizedValue = mid( normalizedValue, 2, len( normalizedValue ) - 2 );
            }
            if (
                len( normalizedValue ) >= 2 &&
                left( normalizedValue, 1 ) == quote &&
                right( normalizedValue, 1 ) == quote
            ) {
                normalizedValue = mid( normalizedValue, 2, len( normalizedValue ) - 2 );
            }
        }
        normalizedValue = replace(
            normalizedValue,
            quote,
            quote & quote,
            "all"
        );

        return "#quote##normalizedValue##quote#";
    }

    /**
     * Parses and wraps a value from the Builder for use in a sql statement.
     *
     * @table The value to parse and wrap.
     *
     * @return string
     */
    public string function wrapAlias( required any value ) {
        return wrapValue( arguments.value );
    }

    function compileRenameTable( blueprint, commandParameters ) {
        try {
            var originalShouldWrapValues = getShouldWrapValues();
            if ( !isNull( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() ) ) {
                setShouldWrapValues( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() );
            }

            var destinationTable = arguments.commandParameters.to;
            if ( variables.nativeIdentifiers ) {
                if ( !getIdentifierParser().findOutside( destinationTable, "." ) ) {
                    destinationTable = qualifyObjectNameForTable( blueprint.getTable(), destinationTable );
                }
            } else if ( listLen( destinationTable, "." ) == 1 && listLen( blueprint.getTable(), "." ) > 1 ) {
                destinationTable = listDeleteAt( blueprint.getTable(), listLen( blueprint.getTable(), "." ), "." ) & "." & destinationTable;
            }

            return concatenate( [
                "RENAME TABLE",
                wrapTable( blueprint.getTable() ),
                "TO",
                wrapTable( destinationTable )
            ] );
        } finally {
            if ( !isNull( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() ) ) {
                setShouldWrapValues( originalShouldWrapValues );
            }
        }
    }

    function compileDropForeignKey( blueprint, commandParameters ) {
        try {
            var originalShouldWrapValues = getShouldWrapValues();
            if ( !isNull( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() ) ) {
                setShouldWrapValues( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() );
            }

            return "ALTER TABLE #wrapTable( blueprint.getTable() )# DROP FOREIGN KEY #wrapValue( commandParameters.name )#";
        } finally {
            if ( !isNull( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() ) ) {
                setShouldWrapValues( originalShouldWrapValues );
            }
        }
    }

    function compileDropAllObjects( required struct options, string schema = "", required SchemaBuilder sb ) {
        try {
            var originalShouldWrapValues = getShouldWrapValues();
            if ( !isNull( arguments.sb.getShouldWrapValues() ) ) {
                setShouldWrapValues( arguments.sb.getShouldWrapValues() );
            }

            var tables = getAllTableNames( options, schema );
            var wrappedTables = [];
            for ( var table in tables ) {
                wrappedTables.append( variables.nativeIdentifiers ? table : wrapTable( table ) );
            }
            var tableList = wrappedTables.toList( ", " );

            var statements = [];
            for (
                var sql in [
                    compileDisableForeignKeyConstraints(),
                    arrayIsEmpty( tables ) ? "" : "DROP TABLE #tableList#",
                    compileEnableForeignKeyConstraints()
                ]
            ) {
                if ( sql != "" ) {
                    statements.append( sql );
                }
            }
            return statements;
        } finally {
            if ( !isNull( arguments.sb.getShouldWrapValues() ) ) {
                setShouldWrapValues( originalShouldWrapValues );
            }
        }
    }

    public string function quoteCatalogIdentifier( required string value ) {
        var tick = chr( 96 );
        return tick & replace(
            arguments.value,
            tick,
            tick & tick,
            "all"
        ) & tick;
    }

    function getAllTableNames( options, schema = "" ) {
        var schemaName = arguments.schema;
        if ( variables.nativeIdentifiers && schemaName != "" ) {
            schemaName = quoteCatalogIdentifier( prepareSchemaIdentifierForLookup( schemaName ) );
        }
        var schemaClause = schemaName == "" ? "" : " FROM " & (
            variables.nativeIdentifiers ? schemaName : wrapValue( schemaName )
        );
        var tablesQuery = runQuery(
            "SHOW FULL TABLES#schemaClause# WHERE table_type = 'BASE TABLE'",
            {},
            options,
            "query"
        );
        var columnName = "";
        for ( var candidateColumnName in tablesQuery.getColumnNames() ) {
            if ( candidateColumnName != "Table_type" ) {
                columnName = listAppend( columnName, candidateColumnName );
            }
        }
        var tables = [];
        for ( var table in tablesQuery ) {
            var tableName = variables.nativeIdentifiers ? quoteCatalogIdentifier( table[ columnName ] ) : table[
                columnName
            ];
            tables.append( schemaName == "" ? tableName : "#schemaName#.#tableName#" );
        }
        return tables;
    }

    /**
     * Compile a table exists check. Without an explicit schema, the lookup is scoped to the
     * current database. Otherwise a table of the same name in any other database on the server
     * is reported as existing.
     */
    function compileTableExists( tableName, schemaName = "" ) {
        var sql = super.compileTableExists( argumentCollection = arguments );
        if ( schemaName == "" ) {
            sql &= " AND #wrapColumn( { "type": "simple", "value": "table_schema" } )# = DATABASE()";
        }
        return sql;
    }

    /**
     * Compile a column exists check. Without an explicit schema, the lookup is scoped to the
     * current database.
     */
    function compileColumnExists( table, column, schema = "" ) {
        var sql = super.compileColumnExists( argumentCollection = arguments );
        if ( schema == "" ) {
            sql &= " AND #wrapColumn( { "type": "simple", "value": "table_schema" } )# = DATABASE()";
        }
        return sql;
    }

    /**
     * Compile a Builder's query into an insert string.
     *
     * @query The Builder instance.
     * @columns The array of columns into which to insert.
     * @values The array of values to insert.
     *
     * @return string
     */
    public string function compileInsert( required QueryBuilder query, required array columns, required array values ) {
        if ( !query.getReturning().isEmpty() ) {
            throw( type = "UnsupportedOperation", message = "This grammar does not support a RETURNING clause" );
        }
        return super.compileInsert( argumentCollection = arguments );
    }

    /**
     * Compile a Builder's query into an insert string ignoring duplicate key values.
     *
     * @qb The Builder instance.
     * @columns The array of columns into which to insert.
     * @target The array of key columns to match.
     * @values The array of values to insert.
     *
     * @return string
     */
    public string function compileInsertIgnore(
        required QueryBuilder qb,
        required array columns,
        required array target,
        required array values
    ) {
        return replace(
            compileInsert( arguments.qb, arguments.columns, arguments.values ),
            "INSERT",
            "INSERT IGNORE",
            "one"
        );
    }

    /**
     * Compile a Builder's query into an insert using string.
     *
     * @query The Builder instance.
     * @columns The array of columns into which to insert.
     * @source The source builder object to insert from.
     *
     * @return string
     */
    public string function compileInsertUsing(
        required any query,
        required array columns,
        required QueryBuilder source
    ) {
        try {
            var originalShouldWrapValues = getShouldWrapValues();
            if ( !isNull( arguments.query.getShouldWrapValues() ) ) {
                setShouldWrapValues( arguments.query.getShouldWrapValues() );
            }

            var wrappedColumns = [];
            for ( var column in arguments.columns ) {
                wrappedColumns.append( wrapColumn( column.formatted ) );
            }
            var columnsString = wrappedColumns.toList( ", " );
            var targetColumns = columnsString == "" ? "" : " (#columnsString#)";

            var cteClause = query.getCommonTables().isEmpty() ? "" : " #compileCommonTables( query, query.getCommonTables() )#";

            return "INSERT INTO #wrapTable( arguments.query.getTableName() )##targetColumns##cteClause# #compileSelect( arguments.source )#";
        } finally {
            if ( !isNull( arguments.query.getShouldWrapValues() ) ) {
                setShouldWrapValues( originalShouldWrapValues );
            }
        }
    }

    /**
     * Compile a Builder's query into a delete string.
     *
     * @query The Builder instance.
     *
     * @return string
     */
    public string function compileDelete( required QueryBuilder query ) {
        if ( !isNull( arguments.query.getOffsetValue() ) ) {
            throw( type = "UnsupportedOperation", message = "MySQL does not support OFFSET on DELETE statements." );
        }
        if ( !arguments.query.getReturning().isEmpty() ) {
            throw(
                type = "UnsupportedOperation",
                message = "This grammar does not support DELETE actions with a RETURNING clause."
            );
        }
        var hasJoins = !arguments.query.getJoins().isEmpty();
        if (
            hasJoins && (
                !arguments.query.getOrders().isEmpty() ||
                !isNull( arguments.query.getLimitValue() )
            )
        ) {
            throw(
                type = "UnsupportedOperation",
                message = "MySQL does not support ORDER BY or LIMIT on multi-table DELETE statements."
            );
        }

        try {
            var originalShouldWrapValues = getShouldWrapValues();
            if ( !isNull( arguments.query.getShouldWrapValues() ) ) {
                setShouldWrapValues( arguments.query.getShouldWrapValues() );
            }

            var sqlFragments = [
                compileCommonTables( query, query.getCommonTables() ),
                "DELETE",
                hasJoins
                 ? (
                    query.getAlias() != ""
                     ? wrapAlias( prefixIdentifier( query.getAlias() ) )
                     : wrapTable( query.getTableName(), false )
                )
                 : "",
                "FROM",
                wrapQueryTable( query ),
                hasJoins ? compileJoins( query, query.getJoins() ) : "",
                compileWheres( query, query.getWheres() ),
                hasJoins ? "" : compileOrders( query, query.getOrders() ),
                hasJoins ? "" : compileLimitValue( query, query.getLimitValue() )
            ];
            var nonEmptyFragments = [];
            for ( var sql in sqlFragments ) {
                if ( sql != "" ) {
                    nonEmptyFragments.append( sql );
                }
            }
            return trim( nonEmptyFragments.toList( " " ) );
        } finally {
            if ( !isNull( arguments.query.getShouldWrapValues() ) ) {
                setShouldWrapValues( originalShouldWrapValues );
            }
        }
    }

    public string function compileUpsert(
        required QueryBuilder qb,
        required array insertColumns,
        required array values,
        required array updateColumns,
        required any updates,
        required array target,
        QueryBuilder source,
        any deleteUnmatched = false,
        boolean matchNulls = false
    ) {
        if ( arguments.matchNulls ) {
            throw(
                type = "UnsupportedOperation",
                message = "This grammar does not support matching NULL target values during an upsert"
            );
        }
        if ( !isBoolean( arguments.deleteUnmatched ) || arguments.deleteUnmatched ) {
            throw( type = "UnsupportedOperation", message = "This grammar does not support DELETE in a upsert clause" );
        }

        try {
            var originalShouldWrapValues = getShouldWrapValues();
            if ( !isNull( arguments.qb.getShouldWrapValues() ) ) {
                setShouldWrapValues( arguments.qb.getShouldWrapValues() );
            }

            var insertString = isNull( arguments.source ) ? this.compileInsert(
                arguments.qb,
                arguments.insertColumns,
                arguments.values
            ) : this.compileInsertUsing( arguments.qb, arguments.insertColumns, arguments.source );
            var updateString = "";
            if ( isArray( arguments.updates ) ) {
                var updateAssignments = [];
                for ( var column in arguments.updateColumns ) {
                    updateAssignments.append(
                        "#wrapColumn( column.formatted )# = VALUES(#wrapColumn( column.formatted )#)"
                    );
                }
                updateString = updateAssignments.toList( ", " );
            } else {
                var updateAssignments = [];
                for ( var column in arguments.updateColumns ) {
                    var equalsClause = "?";
                    if (
                        !isNull( arguments.updates[ column.original ] ) && getUtils().isExpression(
                            arguments.updates[ column.original ]
                        )
                    ) {
                        equalsClause = arguments.updates[ column.original ].getSQL();
                    }
                    updateAssignments.append( "#wrapColumn( column.formatted )# = #equalsClause#" );
                }
                updateString = updateAssignments.toList( ", " );
            }
            return insertString & " ON DUPLICATE KEY UPDATE #updateString#";
        } finally {
            if ( !isNull( arguments.qb.getShouldWrapValues() ) ) {
                setShouldWrapValues( originalShouldWrapValues );
            }
        }
    }

    function compileDisableForeignKeyConstraints() {
        return "SET FOREIGN_KEY_CHECKS=0";
    }

    function compileEnableForeignKeyConstraints() {
        return "SET FOREIGN_KEY_CHECKS=1";
    }

    function generateDefault( column ) {
        if (
            !column.getHasDefaultValue() &&
            column.getType().findNoCase( "TIMESTAMP" ) > 0
        ) {
            if ( column.getIsNullable() ) {
                return "NULL DEFAULT NULL";
            } else {
                column.withCurrent();
            }
        }
        return super.generateDefault( column );
    }

    function wrapDefaultType( column ) {
        if ( shouldQuoteDefaultValue( arguments.column ) ) {
            return quoteStringLiteral( column.getDefaultValue() );
        }
        switch ( column.getType() ) {
            case "boolean":
                return column.getDefaultValue() ? 1 : 0;
            default:
                return column.getDefaultValue();
        }
    }

    function typeChar( column ) {
        return "NCHAR(#column.getLength()#)";
    }

    function typeGUID( column ) {
        return "CHAR(#column.getLength()#)";
    }

    function typeUUID( column ) {
        return typeGUID( column );
    }

    function typeJson( column ) {
        return "JSON";
    }

    function typeJsonb( column ) {
        return "JSON";
    }

    function typeLineString( column ) {
        return "LINESTRING";
    }

    function typePoint( column ) {
        return "POINT";
    }

    function typePolygon( column ) {
        return "POLYGON";
    }

    function typeLongText( column ) {
        return "LONGTEXT";
    }

    function typeMediumText( column ) {
        return "MEDIUMTEXT";
    }

}
