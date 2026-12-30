/**
 * Grammar represents a platform to run sql on.
 *
 * This is the Base Grammar that other grammars can extend to modify
 * the generated sql for their specific platforms.
 */
component displayname="Grammar" accessors="true" singleton {

    /**
     * ColdBox Interceptor Service to announce pre- and post- interception points
     */
    property name="interceptorService" inject="box:interceptorService";

    /**
     * LogBox logger to log out SQL and bindings.
     * If this is not a ColdBox application, a NullLogger will be created in the constructor.
     */
    property name="log" inject="logbox:logger:{this}";

    /**
     * Query utilities shared across multiple models.
     */
    property name="utils";

    /**
     * Global table prefix for the grammar.
     */
    property name="tablePrefix" type="string" default="";

    /**
     * Table alias operator for the grammar.
     */
    property name="tableAliasOperator" type="string" default=" AS ";

    // Dialects override the case rule and supported input delimiters. Only
    // grammars using native mode need a parser.
    variables.identifierWhitespace = " " & chr( 9 ) & chr( 10 ) & chr( 11 ) & chr( 12 ) & chr( 13 );
    variables.nativeIdentifiers = false;
    variables.identifierFold = "preserve";
    variables.allowBrackets = false;
    variables.allowBackticks = false;
    variables.legacyIdentifiersOnly = false;

    /**
     * The maximum number of parameters supported in a single statement.
     * A value of zero indicates no grammar-specific limit.
     */
    this.parameterLimit = 0;

    // Columns emit SELECT even when empty. SQL Server also needs orders for OFFSET.
    variables.optionalSelectComponents = {
        commonTables: true,
        aggregate: true,
        joins: true,
        wheres: true,
        groups: true,
        havings: true,
        unions: true
    };

    /**
     * The different components of a select statement in the order of compilation.
     */
    variables.selectComponents = [
        "commonTables",
        "aggregate",
        "columns",
        "tableName",
        "forClause",
        "joins",
        "wheres",
        "groups",
        "havings",
        "unions",
        "orders",
        "limitValue",
        "offsetValue",
        "lockType"
    ];

    /**
     * Creates a new basic Query Grammar.
     *
     * @utils A collection of query utilities. Default: qb.models.Query.QueryUtils
     *
     * @return qb.models.Grammars.BaseGrammar
     */
    public BaseGrammar function init( qb.models.Query.QueryUtils utils ) {
        if ( isNull( arguments.utils ) ) {
            arguments.utils = new qb.models.Query.QueryUtils();
        }
        variables.utils = arguments.utils;
        variables.tablePrefix = "";
        variables.tableAliasOperator = " AS ";
        variables.cteColumnsRequireParentheses = false;
        variables.shouldWrapValues = true;
        variables.shouldWrapValuesContext = createObject( "java", "java.lang.ThreadLocal" ).init();
        // These are overwritten by WireBox, if it exists.
        variables.interceptorService = new qb.models.Support.NullInterceptorService();
        variables.log = new qb.models.Support.NullLogger();
        return this;
    }

    /**
     * Returns the binding groups in the order they appear in a SELECT statement.
     */
    public array function getSelectBindingOrder( required QueryBuilder query ) {
        if ( !arguments.query.getRawBindings().update.isEmpty() ) {
            return getUpdateBindingOrder( arguments.query );
        }

        return [
            "commonTables",
            "update",
            "insert",
            "aggregate",
            "select",
            "from",
            "join",
            "where",
            "groupBy",
            "having",
            "union",
            "orderBy"
        ];
    }

    /**
     * Returns the concrete grammar used for dialect-specific behavior.
     * Concrete grammars resolve to themselves while proxy grammars may override
     * this method to expose their discovered grammar.
     */
    public any function getResolvedGrammar() {
        return this;
    }

    /**
     * Configures identifier handling for this grammar before building queries.
     */
    public BaseGrammar function setIdentifierMode( required string identifierMode ) {
        if ( arguments.identifierMode != "native" && arguments.identifierMode != "legacy" ) {
            throw( type = "QBInvalidIdentifierMode", message = "identifierMode must be 'legacy' or 'native'." );
        }
        if ( arguments.identifierMode == "native" && !variables.legacyIdentifiersOnly ) {
            if ( !variables.nativeIdentifiers ) {
                variables.identifierParser = new qb.models.Grammars.IdentifierParser(
                    allowBrackets = variables.allowBrackets,
                    allowBackticks = variables.allowBackticks
                );
            }
            variables.nativeIdentifiers = true;
        } else {
            variables.nativeIdentifiers = false;
        }
        return this;
    }

    public string function getIdentifierMode() {
        return variables.nativeIdentifiers ? "native" : "legacy";
    }

    public any function getIdentifierParser() {
        if ( variables.nativeIdentifiers ) {
            return variables.identifierParser;
        }
        return javacast( "null", "" );
    }

    /**
     * Returns whether this grammar can return rows from an INSERT statement.
     */
    public boolean function supportsReturningRowsOnInsert() {
        return false;
    }

    /**
     * Returns whether this grammar can return rows from an UPDATE statement.
     */
    public boolean function supportsReturningRowsOnUpdate() {
        return false;
    }

    /**
     * Returns the binding groups in the order they appear in an UPDATE statement.
     */
    public array function getUpdateBindingOrder( required QueryBuilder query ) {
        return [
            "commonTables",
            "from",
            "join",
            "update",
            "where",
            "groupBy",
            "having",
            "orderBy",
            "union"
        ];
    }

    /**
     * Runs a query through `queryExecute`.
     * This function exists so that platform-specific grammars can override it if needed.
     *
     * @sql The sql string to execute.
     * @bindings The bindings to apply to the query. Default: []
     * @options Any options to pass to `queryExecute`. Default: {}.
     * @returnObject The type of object to return, "query" or "result". Default: "query".
     * @pretend Flag to only pretend to run the query, if true. Default: false.
     * @postProcessHook An optional function to run after executing the query.
     *
     * @return any
     */
    public any function runQuery(
        required string sql,
        any bindings = [],
        struct options = {},
        string returnObject = "query",
        boolean pretend = false,
        function postProcessHook
    ) {
        local.result = "";
        var executionOptions = {};
        structAppend( executionOptions, arguments.options, true );
        var data = {
            "sql": arguments.sql,
            "bindings": arguments.bindings,
            "options": executionOptions,
            "returnObject": arguments.returnObject,
            "pretend": arguments.pretend
        };
        tryPreInterceptor( data );
        data.options.result = "local.result";
        if ( variables.log.canDebug() ) {
            variables.log.debug(
                "Executing sql: #data.sql#",
                "With bindings: #variables.utils.serializeBindings( data.bindings, this )#"
            );
        }
        var startTick = getTickCount();
        data.result = {};
        data.executionTime = 0;
        data.query = javacast( "null", "" );
        if ( !arguments.pretend ) {
            var q = javacast( "null", "" );
            try {
                q = queryExecute( data.sql, data.bindings, data.options );
            } catch ( any failure ) {
                data.executionTime = getTickCount() - startTick;
                data.exception = failure;
                // Observers cannot replace the original query failure.
                try {
                    if ( variables.useAnnounceMethodForInterceptorService ) {
                        variables.interceptorService.announce( "onQBExecuteException", data );
                    } else {
                        variables.interceptorService.processState( "onQBExecuteException", data );
                    }
                } catch ( any observerFailure ) {
                    variables.log.debug( "Failed to notify onQBExecuteException observers", observerFailure );
                } finally {
                    // Neither an observer nor its diagnostic logger may replace the query failure.
                    rethrow;
                }
            }
            data.executionTime = getTickCount() - startTick;
            data.query = isNull( q ) ? javacast( "null", "" ) : q;
            data.result = local.result;
        }
        tryPostInterceptor( data );
        if ( !isNull( arguments.postProcessHook ) ) {
            arguments.postProcessHook( data );
        }
        return arguments.returnObject == "query" ? (
            !structKeyExists( data, "query" ) || isNull( data.query ) ? javacast( "null", "" ) : data.query
        ) : {
            result: data.result,
            query: ( !structKeyExists( data, "query" ) || isNull( data.query ) ? javacast( "null", "" ) : data.query )
        };
    }

    /**
     * This method exists because the API for InterceptorService differs between ColdBox and CommandBox
     */
    private function tryPreInterceptor( data ) {
        param variables.useAnnounceMethodForInterceptorService = structKeyExists( variables.interceptorService, "announce" );
        if ( variables.useAnnounceMethodForInterceptorService ) {
            variables.interceptorService.announce( "preQBExecute", data );
        } else {
            variables.interceptorService.processState( "preQBExecute", data );
        }
        return;
    }

    /**
     * This method exists because the API for InterceptorService differs between ColdBox and CommandBox
     */
    private function tryPostInterceptor( data ) {
        param variables.useAnnounceMethodForInterceptorService = structKeyExists( variables.interceptorService, "announce" );
        if ( variables.useAnnounceMethodForInterceptorService ) {
            variables.interceptorService.announce( "postQBExecute", data );
        } else {
            variables.interceptorService.processState( "postQBExecute", data );
        }
        return;
    }

    /**
     * Compile a Builder's query into a sql string.
     *
     * @query The Builder instance.
     *
     * @return string
     */
    public string function compileSelect(
        required QueryBuilder query,
        boolean includeUnions = true,
        boolean includeCommonTables = true
    ) {
        if ( arguments.query.getValidateDuplicateSelectColumns() && arguments.query.getAggregate().isEmpty() ) {
            arguments.query.getQueryValidator().validateUniqueSelectColumns( arguments.query.getColumns(), this );
        }

        try {
            var originalShouldWrapValues = getShouldWrapValues();
            if ( !isNull( arguments.query.getShouldWrapValues() ) ) {
                setShouldWrapValues( arguments.query.getShouldWrapValues() );
            }

            var queryToCompile = arguments.query;
            if (
                arguments.includeUnions && !queryToCompile.getAggregate().isEmpty() && !queryToCompile
                    .getUnions()
                    .isEmpty()
            ) {
                var aggregate = queryToCompile.getAggregate();
                var unionQuery = queryToCompile
                    .getQueryExecutor()
                    .cloneBuilder( queryToCompile )
                    .setAggregate( {} );
                queryToCompile = queryToCompile
                    .getQueryExecutor()
                    .attachDerivedTableSnapshot(
                        queryToCompile.newQuery().setAggregate( aggregate ),
                        unionQuery,
                        "qb_aggregate_source"
                    );
            }

            var sql = [];

            for ( var component in selectComponents ) {
                if (
                    ( component == "unions" && !arguments.includeUnions ) ||
                    ( component == "commonTables" && !arguments.includeCommonTables )
                ) {
                    continue;
                }
                var args = { "query": queryToCompile, "#component#": invoke( queryToCompile, "get" & component ) };
                if ( structKeyExists( variables.optionalSelectComponents, component ) && args[ component ].isEmpty() ) {
                    continue;
                }
                var func = variables[ "compile#component#" ];
                arrayAppend( sql, func( argumentCollection = args ) );
            }

            return trim( concatenate( sql ) );
        } finally {
            if ( !isNull( arguments.query.getShouldWrapValues() ) ) {
                setShouldWrapValues( originalShouldWrapValues );
            }
        }
    }

    /**
     * Compiles the Common Table Expressions (CTEs).
     *
     * @query The Builder instance.
     * @columns The selected columns.
     *
     * @return string
     */
    private string function compileCommonTables( required QueryBuilder query, required array commonTables ) {
        return getCommonTableExpressionSQL( arguments.query, arguments.commonTables );
    }

    /**
     * Compiles the Common Table Expressions (CTEs).
     *
     * @query                      The Builder instance.
     * @columns                    The selected columns.
     * @supportsRecursiveKeyword   Determines if the current grammar requires the RECURSIVE keyword if any CTEs are recursive.
     *
     * @return string
     */
    private string function getCommonTableExpressionSQL(
        required query,
        required array commonTables,
        boolean supportsRecursiveKeyword = true
    ) {
        if ( arguments.commonTables.isEmpty() ) {
            return "";
        }

        var hasRecursion = false;

        var sql = [];
        for ( var commonTable in arguments.commonTables ) {
            var commonTableSql = commonTable.query.toSQL();

            // generate the optional column definition
            var wrappedColumns = [];
            for ( var value in commonTable.columns ) {
                wrappedColumns.append( wrapColumn( value ) );
            }
            var columns = wrappedColumns.toList();

            // we need to track if any of the CTEs are recursive
            if ( commonTable.recursive ) {
                hasRecursion = true;
            }

            sql.append(
                wrapColumn( commonTable.name ) & (
                    len( columns ) ? " " & ( variables.cteColumnsRequireParentheses ? "(" : "" ) & columns & (
                        variables.cteColumnsRequireParentheses ? ")" : ""
                    ) : ""
                ) & " AS (" & commonTableSql & ")"
            );
        }

        /*
            Most implementations of CTE require the RECURSIVE keyword if *any* single CTE uses recursive,
            but some grammars, like SQL Server, does not support the keyword (as it's not necessary).
        */
        return trim(
            "WITH " & ( arguments.supportsRecursiveKeyword && hasRecursion ? "RECURSIVE " : "" ) & sql.toList( ", " )
        );
    }

    /**
     * Compiles the columns portion of a sql statement.
     *
     * @query The Builder instance.
     * @columns The selected columns.
     *
     * @return string
     */
    private string function compileColumns( required QueryBuilder query, required array columns ) {
        if ( !query.getAggregate().isEmpty() ) {
            return "";
        }
        var select = query.getDistinct() && query.getAggregate().isEmpty() ? "SELECT DISTINCT " : "SELECT ";
        var wrappedColumns = [];
        for ( var column in arguments.columns ) {
            wrappedColumns.append( wrapColumn( column ) );
        }
        return select & wrappedColumns.toList( ", " );
    }

    public string function compileConcat( required string alias, required array items ) {
        return "CONCAT(#arrayToList( items )#) AS #wrapAlias( alias )#";
    }

    /**
     * Compiles the table portion of a sql statement.
     *
     * @query The Builder instance.
     * @from The selected table.
     *
     * @return string
     */
    private string function compileTableName( required QueryBuilder query, required any tableName ) {
        if ( isNull( arguments.tableName ) || ( isSimpleValue( arguments.tableName ) && !len( arguments.tableName ) ) ) {
            return "";
        }

        return "FROM " & wrapQueryTable( arguments.query );
    }

    private string function compileForClause( required QueryBuilder query, any forClause ) {
        if ( isNull( arguments.forClause ) ) {
            return "";
        }

        throw( type = "UnsupportedOperation", message = "This grammar does not support FOR clauses" );
    }

    /**
     * Compiles the joins portion of a sql statement.
     *
     * @query The Builder instance.
     * @joins The selected joins.
     *
     * @return string
     */
    private string function compileJoins( required QueryBuilder query, required array joins ) {
        var joinsArray = [];

        if ( arguments.joins.isEmpty() ) {
            return "";
        }

        for ( var join in arguments.joins ) {
            var joinFunc = variables[ "compile#replace( join.getType(), " ", "", "all" )#join" ];
            joinsArray.append( joinFunc( arguments.query, join ) );
        }

        if ( joinsArray.isEmpty() ) {
            return "";
        }

        return joinsArray.toList( " " );
    }

    private string function compileInnerJoin( required QueryBuilder query, required JoinClause join ) {
        var conditions = compileWheres( arguments.join, arguments.join.getWheres() );
        var table = wrapTable( arguments.join.getTable() );
        return "INNER JOIN #table# #conditions#";
    }

    private string function compileFullJoin( required QueryBuilder query, required JoinClause join ) {
        var conditions = compileWheres( arguments.join, arguments.join.getWheres() );
        var table = wrapTable( arguments.join.getTable() );
        return "FULL JOIN #table# #conditions#";
    }

    private string function compileFullOuterJoin( required QueryBuilder query, required JoinClause join ) {
        var conditions = compileWheres( arguments.join, arguments.join.getWheres() );
        var table = wrapTable( arguments.join.getTable() );
        return "FULL OUTER JOIN #table# #conditions#";
    }

    private string function compileLeftJoin( required QueryBuilder query, required JoinClause join ) {
        var conditions = compileWheres( arguments.join, arguments.join.getWheres() );
        var table = wrapTable( arguments.join.getTable() );
        return "LEFT JOIN #table# #conditions#";
    }

    private string function compileLeftOuterJoin( required QueryBuilder query, required JoinClause join ) {
        var conditions = compileWheres( arguments.join, arguments.join.getWheres() );
        var table = wrapTable( arguments.join.getTable() );
        return "LEFT OUTER JOIN #table# #conditions#";
    }

    private string function compileRightJoin( required QueryBuilder query, required JoinClause join ) {
        var conditions = compileWheres( arguments.join, arguments.join.getWheres() );
        var table = wrapTable( arguments.join.getTable() );
        return "RIGHT JOIN #table# #conditions#";
    }

    private string function compileRightOuterJoin( required QueryBuilder query, required JoinClause join ) {
        var conditions = compileWheres( arguments.join, arguments.join.getWheres() );
        var table = wrapTable( arguments.join.getTable() );
        return "RIGHT OUTER JOIN #table# #conditions#";
    }

    private string function compileCrossJoin( required QueryBuilder query, required JoinClause join ) {
        var conditions = compileWheres( arguments.join, arguments.join.getWheres() );
        var table = wrapTable( arguments.join.getTable() );
        return "CROSS JOIN #table# #conditions#";
    }

    private string function compileOuterApplyJoin( required QueryBuilder query, required JoinClause join ) {
        throw( type = "UnsupportedOperation", message = "This grammar does not support OUTER APPLY joins" );
    }

    private string function compileCrossApplyJoin( required QueryBuilder query, required JoinClause join ) {
        throw( type = "UnsupportedOperation", message = "This grammar does not support CROSS APPLY joins" );
    }

    private string function compileLateralJoin( required QueryBuilder query, required JoinClause join ) {
        throw( type = "UnsupportedOperation", message = "This grammar does not support LATERAL joins" );
    }

    /**
     * Compiles the where portion of a sql statement.
     *
     * @query The Builder instance.
     * @wheres The where clauses.
     *
     * @return string
     */
    private string function compileWheres( required QueryBuilder query, array wheres = [] ) {
        var wheresArray = [];

        if ( arguments.wheres.isEmpty() ) {
            return "";
        }

        for ( var where in arguments.wheres ) {
            var whereFunc = variables[ "where#where.type#" ];
            var sql = uCase( where.combinator ) & " " & whereFunc( query, where );
            wheresArray.append( sql );
        }

        if ( wheresArray.isEmpty() ) {
            return "";
        }

        var whereList = wheresArray.toList( " " );
        var conjunction = query.isJoin() ? "ON" : "WHERE";

        return trim( "#conjunction# #removeLeadingCombinator( whereList )#" );
    }

    /**
     * Compiles a basic where statement.
     *
     * @query The Builder instance.
     * @where The where clause to compile.
     *
     * @return string
     */
    private string function whereBasic( required QueryBuilder query, required struct where ) {
        if ( !isStruct( where ) ) {
            return;
        }

        var placeholder = "?";
        if ( !isNull( where.value ) && variables.utils.isExpression( where.value ) ) {
            placeholder = where.value.getSql();
        }

        var column = where.column.type == "jsonPath"
         ? compileJsonScalarComparison(
            where.column.value,
            isNull( where.value ) ? javacast( "null", "" ) : where.value
        )
         : wrapColumn( where.column );

        return trim( "#column# #uCase( where.operator )# #placeholder#" );
    }

    private string function whereJsonContains( required QueryBuilder query, required struct where ) {
        var predicate = compileJsonContains( where.path.value );
        return where.negate ? "NOT (#predicate#)" : predicate;
    }

    private string function whereJsonExists( required QueryBuilder query, required struct where ) {
        var predicate = compileJsonExists( where.path.value );
        return where.negate ? "NOT (#predicate#)" : predicate;
    }

    private string function whereJsonLength( required QueryBuilder query, required struct where ) {
        return "#compileJsonLength( where.path.value )# #uCase( where.operator )# ?";
    }

    /**
     * Compiles a raw where statement.
     *
     * @query The Builder instance.
     * @where The where clause to compile.
     *
     * @return string
     */
    private string function whereRaw( required QueryBuilder query, required struct where ) {
        return where.sql;
    }

    /**
     * Compiles a column where statement.
     *
     * @query The Builder instance.
     * @where The where clause to compile.
     *
     * @return string
     */
    private string function whereColumn( required QueryBuilder query, required struct where ) {
        return trim( "#wrapColumn( where.first )# #where.operator# #wrapColumn( where.second )#" );
    }

    /**
     * Compiles a nested where statement.
     *
     * @query The Builder instance.
     * @where The where clause to compile.
     *
     * @return string
     */
    private string function whereNested( required QueryBuilder query, required struct where ) {
        var sql = compileWheres( arguments.where.query, arguments.where.query.getWheres() );
        return "(" & trim( removeLeadingFilterKeyword( sql ) ) & ")";
    }

    /**
     * Compiles a subselect where statement.
     *
     * @query The Builder instance.
     * @where The where clause to compile.
     *
     * @return string
     */
    private string function whereSub( required QueryBuilder query, required struct where ) {
        return "#wrapColumn( where.column )# #where.operator# (#compileSelect( where.query )#)";
    }

    /**
     * Compiles an exists where statement.
     *
     * @query The Builder instance.
     * @where The where clause to compile.
     *
     * @return string
     */
    private string function whereExists( required QueryBuilder query, required struct where ) {
        return "EXISTS (#compileSelect( where.query )#)";
    }

    /**
     * Compiles a not exists where statement.
     *
     * @query The Builder instance.
     * @where The where clause to compile.
     *
     * @return string
     */
    private string function whereNotExists( required QueryBuilder query, required struct where ) {
        return "NOT EXISTS (#compileSelect( where.query )#)";
    }

    /**
     * Compiles a null where statement.
     *
     * @query The Builder instance.
     * @where The where clause to compile.
     *
     * @return string
     */
    private string function whereNull( required QueryBuilder query, required struct where ) {
        return "#wrapColumn( where.column )# IS NULL";
    }

    /**
     * Compiles a null where subselect statement.
     *
     * @query The Builder instance.
     * @where The where clause to compile.
     *
     * @return string
     */
    private string function whereNullSub( required QueryBuilder query, required struct where ) {
        return "(#compileSelect( where.query )#) IS NULL";
    }

    /**
     * Compiles a not null where statement.
     *
     * @query The Builder instance.
     * @where The where clause to compile.
     *
     * @return string
     */
    private string function whereNotNull( required QueryBuilder query, required struct where ) {
        return "#wrapColumn( where.column )# IS NOT NULL";
    }

    /**
     * Compiles a not null where subselect statement.
     *
     * @query The Builder instance.
     * @where The where clause to compile.
     *
     * @return string
     */
    private string function whereNotNullSub( required QueryBuilder query, required struct where ) {
        return "(#compileSelect( where.query )#) IS NOT NULL";
    }

    /**
     * Compiles a between where statement.
     *
     * @query The Builder instance.
     * @where The where clause to compile.
     *
     * @return string
     */
    private string function whereBetween( required QueryBuilder query, required struct where ) {
        var start = !where.keyExists( "start" ) || isNull( where.start ) ? "?" : (
            variables.utils.isExpression( where.start ) ? where.start.getSql() : (
                variables.utils.isBuilder( where.start ) ? "(#compileSelect( where.start )#)" : "?"
            )
        );
        var end = !where.keyExists( "end" ) || isNull( where.end ) ? "?" : (
            variables.utils.isExpression( where.end ) ? where.end.getSql() : (
                variables.utils.isBuilder( where.end ) ? "(#compileSelect( where.end )#)" : "?"
            )
        );
        return "#wrapColumn( where.column )# BETWEEN #start# AND #end#";
    }

    /**
     * Compiles a not between where statement.
     *
     * @query The Builder instance.
     * @where The where clause to compile.
     *
     * @return string
     */
    private string function whereNotBetween( required QueryBuilder query, required struct where ) {
        var start = !where.keyExists( "start" ) || isNull( where.start ) ? "?" : (
            variables.utils.isExpression( where.start ) ? where.start.getSql() : (
                variables.utils.isBuilder( where.start ) ? "(#compileSelect( where.start )#)" : "?"
            )
        );
        var end = !where.keyExists( "end" ) || isNull( where.end ) ? "?" : (
            variables.utils.isExpression( where.end ) ? where.end.getSql() : (
                variables.utils.isBuilder( where.end ) ? "(#compileSelect( where.end )#)" : "?"
            )
        );
        return "#wrapColumn( where.column )# NOT BETWEEN #start# AND #end#";
    }

    /**
     * Compiles an in where statement.
     *
     * @query The Builder instance.
     * @where The where clause to compile.
     *
     * @return string
     */
    private string function whereIn( required QueryBuilder query, required struct where ) {
        var placeholderString = compileWhereInPlaceholders( where.values );
        if ( placeholderString == "" ) {
            return "0 = 1";
        }
        return "#wrapColumn( where.column )# IN (#placeholderString#)";
    }

    /**
     * Compiles a not in where statement.
     *
     * @query The Builder instance.
     * @where The where clause to compile.
     *
     * @return string
     */
    private string function whereNotIn( required QueryBuilder query, required struct where ) {
        var placeholderString = compileWhereInPlaceholders( where.values );
        if ( placeholderString == "" ) {
            return "1 = 1";
        }
        return "#wrapColumn( where.column )# NOT IN (#placeholderString#)";
    }

    /**
     * Compiles placeholders for IN values while preserving sparse and null array positions.
     */
    private string function compileWhereInPlaceholders( required array values ) {
        var placeholders = [];
        if ( arguments.values.isEmpty() ) {
            return "";
        }
        arrayResize( placeholders, arguments.values.len() );
        for ( var valueIndex = 1; valueIndex <= arguments.values.len(); valueIndex++ ) {
            if ( !arrayIsDefined( arguments.values, valueIndex ) || isNull( arguments.values[ valueIndex ] ) ) {
                placeholders[ valueIndex ] = "?";
                continue;
            }
            var value = arguments.values[ valueIndex ];
            placeholders[ valueIndex ] = isSimpleValue( value ) || !variables.utils.isExpression( value )
             ? "?"
             : value.getSql();
        }
        return placeholders.toList( ", " );
    }

    /**
     * Compiles a bulk IN or NOT IN statement using one serialized binding.
     *
     * @query The Builder instance.
     * @where The where clause to compile.
     *
     * @return string
     */
    private string function whereInBulk( required QueryBuilder query, required struct where ) {
        if ( arguments.where.isEmpty ) {
            return arguments.where.negate ? "1 = 1" : "0 = 1";
        }

        var operator = arguments.where.negate ? "NOT IN" : "IN";
        return "#wrapColumn( arguments.where.column )# #operator# (#compileWhereInBulkValues( arguments.where.sqlType )#)";
    }

    /**
     * Compiles the row-producing subquery for a bulk IN statement.
     * Grammars with a native single-parameter strategy should override this method.
     *
     * @sqlType The database SQL type to use for each value.
     *
     * @return string
     */
    public string function compileWhereInBulkValues( required string sqlType ) {
        throw( type = "UnsupportedOperation", message = "This grammar does not support bulk IN statements." );
    }

    /**
     * Maps an inferred CF SQL type to a database-native type for a bulk IN statement.
     *
     * @sqlType The inferred CF SQL type.
     *
     * @return string
     */
    public string function resolveWhereInBulkSqlType( required string sqlType ) {
        var normalizedSqlType = trim( arguments.sqlType ).uCase();
        return left( normalizedSqlType, 7 ) == "CF_SQL_"
         ? right( normalizedSqlType, len( normalizedSqlType ) - 7 )
         : normalizedSqlType;
    }

    /**
     * Compiles a in subselect where statement.
     *
     * @query The Builder instance.
     * @where The where clause to compile.
     *
     * @return string
     */
    private string function whereInSub( required QueryBuilder query, required struct where ) {
        return "#wrapColumn( where.column )# IN (#compileSelect( where.query )#)";
    }

    /**
     * Compiles a not in subselect where statement.
     *
     * @query The Builder instance.
     * @where The where clause to compile.
     *
     * @return string
     */
    private string function whereNotInSub( required QueryBuilder query, required struct where ) {
        return "#wrapColumn( where.column )# NOT IN (#compileSelect( where.query )#)";
    }

    /**
     * Compiles the group by portion of a sql statement.
     *
     * @query The Builder instance.
     * @wheres The group clauses.
     *
     * @return string
     */
    private string function compileGroups( required QueryBuilder query, required array groups ) {
        if ( groups.isEmpty() ) {
            return "";
        }

        var wrappedGroups = [];
        for ( var group in arguments.groups ) {
            wrappedGroups.append( wrapColumn( group ) );
        }
        return trim( "GROUP BY #wrappedGroups.toList( ", " )#" );
    }

    /**
     * Compiles the having portion of a sql statement.
     *
     * @query The Builder instance.
     * @havings The having clauses.
     *
     * @return string
     */
    private string function compileHavings( required QueryBuilder query, required array havings ) {
        if ( arguments.havings.isEmpty() ) {
            return "";
        }
        var sql = [];
        for ( var having in arguments.havings ) {
            sql.append( compileHaving( having ) );
        }
        return trim( "HAVING #removeLeadingCombinator( sql.toList( " " ) )#" );
    }

    /**
     * Compiles a single having clause.
     *
     * @having The having clauses.
     *
     * @return string
     */
    private string function compileHaving( required struct having ) {
        if ( having.type == "raw" ) {
            return trim( "#having.combinator# #having.column.getSQL()#" );
        }
        var placeholder = !isNull( having.value ) && variables.utils.isExpression( having.value )
         ? having.value.getSQL()
         : "?";
        return trim( "#having.combinator# #wrapColumn( having.column )# #having.operator# #placeholder#" );
    }


    /**
     * Compiles the UNION portion of a sql statement.
     *
     * @query The Builder instance.
     * @orders The union clauses.
     *
     * @return string
     */
    private string function compileUnions( required QueryBuilder query, required array unions ) {
        if ( arguments.unions.isEmpty() ) {
            return "";
        }

        var sql = [];
        for ( var union in arguments.unions ) {
            /*
             * No queries being unioned to the origin query can contain an ORDER BY clause, only the outer-most
             * QueryBuilder instance can actually have a defined orderBy().
             */
            if ( union.query.getOrders().len() ) {
                throw(
                    type = "OrderByNotAllowed",
                    message = "The ORDER BY clause is not allowed in a UNION statement.",
                    detail = "A QueryBuilder instance used in a UNION statement is cannot have any ORDER BY clause, as this is not allowed by SQL. Only the outer most query is allowed to specify an ORDER BY clause which will be used on the unioned queries."
                );
            }

            var unionSql = union.query.toSQL();
            sql.append( "UNION " & ( union.all ? "ALL " : "" ) & unionSql );
        }

        return trim( arrayToList( sql, " " ) );
    }

    /**
     * Compiles the order by portion of a sql statement.
     *
     * @query The Builder instance.
     * @orders The where clauses.
     *
     * @return string
     */
    private string function compileOrders( required QueryBuilder query, required array orders ) {
        if ( orders.isEmpty() ) {
            return "";
        }

        var orderBys = [];
        for ( var orderBy in arguments.orders ) {
            if ( orderBy.direction == "raw" ) {
                orderBys.append( orderBy.column.getSQL() );
            } else if ( orderBy.direction == "random" ) {
                orderBys.append( orderByRandom() );
            } else if ( orderBy.keyExists( "query" ) ) {
                orderBys.append( "(#this.compileSelect( orderBy.query )#) #uCase( orderBy.direction )#" );
            } else {
                orderBys.append( "#wrapColumn( orderBy.column )# #uCase( orderBy.direction )#" );
            }
        }

        return "ORDER BY #orderBys.toList( ", " )#";
    }

    private string function orderByRandom() {
        return "RANDOM()";
    }

    /**
     * Compiles the limit portion of a sql statement.
     *
     * @query The Builder instance.
     * @limitValue The limit clauses.
     *
     * @return string
     */
    private string function compileLimitValue( required QueryBuilder query, limitValue ) {
        if ( isNull( arguments.limitValue ) ) {
            return "";
        }
        return "LIMIT #limitValue#";
    }

    /**
     * Compiles the offset portion of a sql statement.
     *
     * @query The Builder instance.
     * @offsetValue The offset value.
     *
     * @return string
     */
    private string function compileOffsetValue( required QueryBuilder query, offsetValue ) {
        if ( isNull( arguments.offsetValue ) ) {
            return "";
        }
        return "OFFSET #offsetValue#";
    }

    /**
     * Compiles the lock portion of a sql statement.
     *
     * @query The Builder instance.
     * @lockType The lock type to compile.
     *
     * @return string
     */
    private string function compileLockType( required query, required string lockType ) {
        switch ( arguments.lockType ) {
            case "shared":
                return "LOCK IN SHARE MODE";
            case "update":
                return "FOR UPDATE";
            case "updateSkipLocked":
                return "FOR UPDATE SKIP LOCKED";
            case "custom":
                return arguments.query.getLockValue();
            case "none":
            case "nolock":
            default:
                return "";
        }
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
    public string function compileInsert( required any query, required array columns, required array values ) {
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

            var placeholderRows = [];
            for ( var valueArray in arguments.values ) {
                var placeholders = [];
                for ( var item in valueArray ) {
                    placeholders.append( getUtils().isExpression( item ) ? item.getSQL() : "?" );
                }
                placeholderRows.append( "(" & placeholders.toList( ", " ) & ")" );
            }
            var placeholderString = placeholderRows.toList( ", " );
            return trim( "INSERT INTO #wrapTable( query.getTableName() )# (#columnsString#) VALUES #placeholderString#" );
        } finally {
            if ( !isNull( arguments.query.getShouldWrapValues() ) ) {
                setShouldWrapValues( originalShouldWrapValues );
            }
        }
    }

    /**
     * Whether this grammar provides a native bulk insert strategy.
     */
    public boolean function supportsBulkInsert() {
        return false;
    }

    /**
     * Resolve the complete set of columns present across all rows in a multi-row insert.
     *
     * @values The rows to inspect.
     *
     * @return The unique column names in first-seen order.
     */
    public array function resolveInsertColumnNames( required array values ) {
        var columnNames = [];
        var seenColumns = {};

        for ( var row in arguments.values ) {
            if ( !isStruct( row ) ) {
                throw( type = "InvalidSQLType", message = "Please pass an array of structs mapping columns to values" );
            }

            for ( var key in row ) {
                if ( !seenColumns.keyExists( key ) ) {
                    seenColumns[ key ] = key;
                    columnNames.append( key );
                } else if (
                    variables.nativeIdentifiers && compare( seenColumns[ key ], key ) != 0 &&
                    compare(
                        prepareSchemaIdentifierForLookup( seenColumns[ key ] ),
                        prepareSchemaIdentifierForLookup( key )
                    ) != 0
                ) {
                    throw(
                        type = "DuplicateWriteColumn",
                        message = "Insert keys [#seenColumns[ key ]#] and [#key#] differ only by case and refer to different identifiers."
                    );
                }
            }
        }

        return columnNames;
    }

    /**
     * Prepare values and column metadata for a grammar's native bulk insert compiler.
     *
     * @query The Builder instance.
     * @values The rows to insert.
     * @sqlTypes Explicit SQL types keyed by column name.
     */
    public struct function prepareBulkInsert( required any query, required array values, required struct sqlTypes ) {
        var columns = [];
        for ( var columnName in resolveInsertColumnNames( arguments.values ) ) {
            var formatted = arguments.query.applyColumnFormatter( columnName );
            formatted = variables.nativeIdentifiers ? arguments.query.unqualifyColumn( formatted ) : listLast(
                formatted,
                "."
            );
            columns.append( { "original": columnName, "formatted": { "type": "simple", "value": formatted } } );
        }
        if ( variables.nativeIdentifiers ) {
            arguments.query.validateWriteColumns( columns );
        }
        columns = sortColumnsByFormattedValue( columns );

        for ( var row in arguments.values ) {
            for ( var column in columns ) {
                if (
                    row.keyExists( column.original ) &&
                    !isNull( row[ column.original ] ) &&
                    getUtils().isExpression( row[ column.original ] )
                ) {
                    throw( type = "InvalidBulkValue", message = "Bulk insert values cannot contain SQL expressions." );
                }
            }
        }

        return prepareBulkInsertValues( arguments.values, columns, arguments.sqlTypes );
    }

    /**
     * Sort normalized column definitions without allocating a comparator closure.
     */
    private array function sortColumnsByFormattedValue( required array columns ) {
        for ( var i = 2; i <= arguments.columns.len(); i++ ) {
            var currentColumn = arguments.columns[ i ];
            var position = i - 1;
            while (
                position >= 1 &&
                compareNoCase( currentColumn.formatted.value, arguments.columns[ position ].formatted.value ) < 0
            ) {
                arguments.columns[ position + 1 ] = arguments.columns[ position ];
                position--;
            }
            arguments.columns[ position + 1 ] = currentColumn;
        }
        return arguments.columns;
    }

    /**
     * Prepare database-specific values and metadata for a native bulk insert.
     *
     * @values The rows to insert.
     * @columns The normalized columns to insert.
     * @sqlTypes Explicit SQL types keyed by column name.
     */
    public struct function prepareBulkInsertValues(
        required array values,
        required array columns,
        required struct sqlTypes
    ) {
        throw( type = "UnsupportedOperation", message = "This grammar does not support native bulk inserts." );
    }

    /**
     * Compile a native bulk insert statement.
     *
     * @query The Builder instance.
     * @columns The columns and resolved SQL types to insert.
     */
    public string function compileBulkInsert( required any query, required array columns ) {
        throw( type = "UnsupportedOperation", message = "This grammar does not support native bulk inserts." );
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
        return compileUpsert(
            arguments.qb,
            arguments.columns,
            arguments.values,
            [],
            [],
            arguments.target
        );
    }

    /**
     * Compiles the target-column comparisons for a MERGE-style upsert.
     *
     * @target The columns used to match source and target rows.
     * @matchNulls Whether two NULL target values should be considered a match.
     *
     * @return The compiled match predicate.
     */
    public string function compileUpsertTargetConstraint( required array target, boolean matchNulls = false ) {
        var constraints = [];
        for ( var column in arguments.target ) {
            var targetColumn = wrapColumn( { "type": "simple", "value": "qb_target.#column.formatted.value#" } );
            var sourceColumn = wrapColumn( { "type": "simple", "value": "qb_src.#column.formatted.value#" } );
            var equality = "#targetColumn# = #sourceColumn#";
            constraints.append(
                arguments.matchNulls
                 ? "(#equality# OR (#targetColumn# IS NULL AND #sourceColumn# IS NULL))"
                 : equality
            );
        }
        return constraints.toList( " AND " );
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

            return trim(
                compileCommonTables( query, query.getCommonTables() ) & " INSERT INTO #wrapTable( arguments.query.getTableName() )##targetColumns# #compileSelect( arguments.source )#"
            );
        } finally {
            if ( !isNull( arguments.query.getShouldWrapValues() ) ) {
                setShouldWrapValues( originalShouldWrapValues );
            }
        }
    }

    /**
     * Compile a Builder's query into an update string.
     *
     * @query The Builder instance.
     * @columns The array of columns into which to insert.
     *
     * @return string
     */
    public string function compileUpdate(
        required QueryBuilder query,
        required array columns,
        required struct updateMap
    ) {
        if ( !arguments.query.getReturning().isEmpty() ) {
            throw( type = "UnsupportedOperation", message = "This grammar does not support a RETURNING clause" );
        }

        try {
            var originalShouldWrapValues = getShouldWrapValues();
            if ( !isNull( arguments.query.getShouldWrapValues() ) ) {
                setShouldWrapValues( arguments.query.getShouldWrapValues() );
            }

            var updateAssignments = [];
            for ( var column in arguments.columns ) {
                var value = arguments.updateMap[ column.original ];
                var assignment = "?";
                if ( utils.isExpression( value ) ) {
                    assignment = value.getSql();
                } else if ( utils.isBuilder( value ) ) {
                    assignment = "(#value.toSQL()#)";
                }
                updateAssignments.append( "#wrapColumn( column.formatted )# = #assignment#" );
            }
            var updateList = updateAssignments.toList( ", " );

            var updateStatement = "UPDATE #wrapQueryTable( query )#";

            if ( !arguments.query.getJoins().isEmpty() ) {
                updateStatement &= " " & compileJoins( arguments.query, arguments.query.getJoins() );
            }

            return trim(
                updateStatement & " SET #updateList# #compileWheres( query, query.getWheres() )# #compileLimitValue( query, query.getLimitValue() )#"
            );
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
        if ( !arguments.query.getCommonTables().isEmpty() ) {
            throw(
                type = "UnsupportedOperation",
                message = "This grammar does not support DELETE statements with Common Table Expressions."
            );
        }
        if ( !arguments.query.getReturning().isEmpty() ) {
            throw(
                type = "UnsupportedOperation",
                message = "This grammar does not support DELETE actions with a RETURNING clause."
            );
        }

        if ( !arguments.query.getJoins().isEmpty() ) {
            throw(
                type = "UnsupportedOperation",
                message = "This grammar does not support DELETE actions with JOIN clause(s)."
            );
        }

        try {
            var originalShouldWrapValues = getShouldWrapValues();
            if ( !isNull( arguments.query.getShouldWrapValues() ) ) {
                setShouldWrapValues( arguments.query.getShouldWrapValues() );
            }

            return trim( "DELETE FROM #wrapQueryTable( query )# #compileWheres( query, query.getWheres() )#" );
        } finally {
            if ( !isNull( arguments.query.getShouldWrapValues() ) ) {
                setShouldWrapValues( originalShouldWrapValues );
            }
        }
    }

    /**
     * Compile a Builder's query into an aggregate select string.
     *
     * @query The Builder instance.
     * @aggregate The aggregate query to execute.
     *
     * @return string
     */
    private string function compileAggregate( required QueryBuilder query, required struct aggregate ) {
        if ( aggregate.isEmpty() ) {
            return "";
        }

        try {
            var originalShouldWrapValues = getShouldWrapValues();
            if ( !isNull( arguments.query.getShouldWrapValues() ) ) {
                setShouldWrapValues( arguments.query.getShouldWrapValues() );
            }
            var shouldIncludeDistinct = query.getDistinct() && aggregate.column.type == "simple" && aggregate.column.value != "*";
            var aggString = "#uCase( aggregate.type )#(#shouldIncludeDistinct ? "DISTINCT " : ""##wrapColumn( aggregate.column )#)";
            if ( aggregate.keyExists( "defaultValue" ) && !isNull( aggregate.defaultValue ) ) {
                aggString = "COALESCE(#aggString#, #aggregate.defaultValue#)";
            }

            return "SELECT #aggString# AS ""aggregate""";
        } finally {
            if ( !isNull( arguments.query.getShouldWrapValues() ) ) {
                setShouldWrapValues( originalShouldWrapValues );
            }
        }
    }

    /**
     * Returns an array of sql concatenated together with empty spaces.
     *
     * @sql An array of sql fragments.
     *
     * @return string
     */
    private string function concatenate( required array sql, string separator = " " ) {
        var fragments = [];
        for ( var item in arguments.sql ) {
            if ( item != "" ) {
                fragments.append( item );
            }
        }
        return arrayToList( fragments, arguments.separator );
    }

    /**
     * Removes the leading "AND" or "OR" from a sql fragment.
     *
     * @whereList The sql fragment
     *
     * @return string;
     */
    private string function removeLeadingCombinator( required string whereList ) {
        return reReplaceNoCase( whereList, "and\s|or\s", "", "one" );
    }

    /**
     * Removes the leading "AND" or "OR" from a sql fragment.
     *
     * @whereList The sql fragment
     *
     * @return string;
     */
    private string function removeLeadingFilterKeyword( required string whereList ) {
        return reReplaceNoCase( whereList, "where\s|on\s", "", "one" );
    }

    /**
     * Parses and wraps a table from the Builder for use in a sql statement.
     *
     * @table The table to parse and wrap.
     *
     * @return string
     */
    public string function wrapTable( required any table, boolean includeAlias = true ) {
        // if we have a raw expression, just return it as-is
        if ( variables.utils.isExpression( arguments.table ) ) {
            return arguments.table.getSql();
        }

        var tableValue = trim( toString( arguments.table ) );
        if ( variables.nativeIdentifiers && findOneOf( """'[`", tableValue ) && left( tableValue, 1 ) != "(" ) {
            return wrapDelimitedName( tableValue, true, arguments.includeAlias );
        }
        if (
            !findOneOf( variables.identifierWhitespace, tableValue ) &&
            variables.utils.isNotSubQuery( tableValue )
        ) {
            if ( len( tableValue ) && !find( ".", tableValue ) ) {
                return wrapValue( getTablePrefix() & tableValue );
            }
            var simpleTableParts = tableValue.listToArray( "." );
            var wrappedSimpleTableParts = [];
            for ( var simpleTableIndex = 1; simpleTableIndex <= simpleTableParts.len(); simpleTableIndex++ ) {
                wrappedSimpleTableParts.append(
                    wrapValue(
                        simpleTableIndex == simpleTableParts.len()
                         ? getTablePrefix() & simpleTableParts[ simpleTableIndex ]
                         : simpleTableParts[ simpleTableIndex ]
                    )
                );
            }
            return wrappedSimpleTableParts.toList( "." );
        }

        var parts = explodeTable( arguments.table );
        if ( getUtils().isNotSubQuery( parts.table ) ) {
            var tableParts = parts.table.listToArray( "." );
            var wrappedTableParts = [];
            for ( var i = 1; i <= tableParts.len(); i++ ) {
                wrappedTableParts.append(
                    wrapValue( i == tableParts.len() ? getTablePrefix() & tableParts[ i ] : tableParts[ i ] )
                );
            }
            parts.table = wrappedTableParts.toList( "." );
        }
        if ( !parts.alias.len() ) {
            return parts.table;
        }

        if ( !arguments.includeAlias ) {
            return parts.table;
        }

        return parts.table & getTableAliasOperator() & wrapAlias( getTablePrefix() & parts.alias );
    }

    /**
     * Wraps a builder's table together with its separately tracked alias.
     *
     * @query The query builder whose table should be wrapped.
     * @includeAlias Whether to include the builder's table alias.
     *
     * @return string
     */
    public string function wrapQueryTable( required QueryBuilder query, boolean includeAlias = true ) {
        var table = arguments.query.getTableName();
        if (
            arguments.includeAlias &&
            !getUtils().isExpression( table ) &&
            arguments.query.getAlias() != ""
        ) {
            table &= " #arguments.query.getAlias()#";
        }
        return wrapTable( table, arguments.includeAlias );
    }

    public struct function explodeTable( required string table ) {
        var parts = { "alias": "", "table": trim( arguments.table ) };
        if ( variables.nativeIdentifiers && findOneOf( """'[`", parts.table ) && left( parts.table, 1 ) != "(" ) {
            var parsed = variables.identifierParser.parseAlias( parts.table );
            return { table: parsed.name, alias: parsed.alias };
        }

        // Quick check to see if we should bother to use a regex to look for a table alias
        if ( reFind( "\s", parts.table ) ) {
            var matches = reFindNoCase(
                "^(.+?)\s+(?:AS\s+)?(\S+)\s*$",
                parts.table,
                1,
                true
            );
            if ( matches.pos.len() >= 3 && matches.pos[ 1 ] > 0 ) {
                parts.alias = trim( mid( parts.table, matches.pos[ 3 ], matches.len[ 3 ] ) );
                parts.table = trim( mid( parts.table, matches.pos[ 2 ], matches.len[ 2 ] ) );
            }
        }

        return parts;
    }

    /**
     * The prefix belongs inside a delimited table or alias, never on its schema.
     */
    public string function prefixIdentifier( required string value ) {
        var prefix = getTablePrefix();
        if ( variables.nativeIdentifiers && len( prefix ) && variables.identifierParser.isDelimited( arguments.value ) ) {
            return quoteCatalogIdentifier( prefix & variables.identifierParser.decode( arguments.value ) );
        }
        return prefix & arguments.value;
    }

    /**
     * Do not scan already compiled SQL for delimiters in a derived table.
     */
    public string function wrapDerivedTable( required string sql, required string alias ) {
        return "(#arguments.sql#)" & getTableAliasOperator() & wrapAlias( prefixIdentifier( arguments.alias ) );
    }

    private string function wrapDelimitedName(
        required string value,
        required boolean isTable,
        boolean includeAlias = true
    ) {
        var parsed = variables.identifierParser.parseName( arguments.value );
        var parts = parsed.parts;
        for ( var i = 1; i <= parts.len(); i++ ) {
            var part = trim( parts[ i ] );
            if ( !len( part ) ) {
                throw( type = "QBInvalidIdentifier", message = "Expected a name on both sides of the qualifier." );
            }
            parts[ i ] = wrapValue( arguments.isTable && i == parts.len() ? prefixIdentifier( part ) : part );
        }
        var wrapped = parts.toList( "." );
        if ( !arguments.includeAlias || !len( parsed.alias ) ) {
            return wrapped;
        }
        return arguments.isTable
         ? wrapped & getTableAliasOperator() & wrapAlias( prefixIdentifier( parsed.alias ) )
         : wrapped & " AS " & wrapValue( parsed.alias );
    }

    /**
     * Parses and wraps a column from the Builder for use in a sql statement.
     *
     * @column The column to parse and wrap.
     *
     * @return string
     */
    public string function wrapColumn( required any column ) {
        if ( arguments.column.type == "raw" ) {
            return trim( arguments.column.value.getSQL() );
        }

        if ( arguments.column.type == "builder" ) {
            if ( variables.nativeIdentifiers ) {
                return wrapDerivedTable( arguments.column.value.toSQL(), arguments.column.alias );
            }
            return trim( wrapTable( "(#arguments.column.value.toSQL()#) AS #arguments.column.alias#" ) );
        }

        if ( arguments.column.type == "jsonPath" ) {
            var jsonSql = compileJsonScalar( arguments.column.value );
            return arguments.column.keyExists( "alias" )
             ? jsonSql & " AS " & wrapValue( arguments.column.alias )
             : jsonSql;
        }

        var columnValue = arguments.column.value;
        if ( !findOneOf( variables.identifierWhitespace, columnValue ) ) {
            var dot = find( ".", columnValue );
            if ( len( columnValue ) && !dot ) {
                return wrapValue( columnValue );
            }
            if ( variables.nativeIdentifiers && findOneOf( """'[`", columnValue ) ) {
                return wrapDelimitedName( columnValue, false );
            }
            // Avoid two temporary arrays for the common table.column form.
            if ( dot > 1 && dot < len( columnValue ) && !find( ".", columnValue, dot + 1 ) ) {
                return wrapValue( left( columnValue, dot - 1 ) ) & "." & wrapValue(
                    mid( columnValue, dot + 1, len( columnValue ) )
                );
            }
            var simpleColumnParts = [];
            for ( var simpleColumnPart in columnValue.listToArray( "." ) ) {
                simpleColumnParts.append( wrapValue( simpleColumnPart ) );
            }
            return simpleColumnParts.toList( "." );
        }

        if ( variables.nativeIdentifiers && findOneOf( """'[`", columnValue ) ) {
            return wrapDelimitedName( columnValue, false );
        }
        var columnParts = explodeColumnAlias( columnValue );
        arguments.column = columnParts.column;
        var alias = columnParts.alias;
        var wrappedColumnParts = [];
        for ( var columnPart in arguments.column.listToArray( "." ) ) {
            wrappedColumnParts.append( wrapValue( columnPart ) );
        }
        arguments.column = wrappedColumnParts.toList( "." );
        if ( !alias.len() ) {
            return arguments.column;
        }
        return arguments.column & " AS " & wrapValue( alias );
    }

    /**
     * Compiles scalar extraction for a JSON path.
     */
    public string function compileJsonScalar( required struct jsonPath ) {
        throw( type = "UnsupportedOperation", message = "This grammar does not support JSON paths" );
    }

    /**
     * Compiles a JSON scalar used in a comparison. Grammars may cast the scalar
     * based on the comparison value when their JSON extraction is text-only.
     */
    public string function compileJsonScalarComparison( required struct jsonPath, any value ) {
        return compileJsonScalar( arguments.jsonPath );
    }

    /**
     * Compiles a JSON containment predicate.
     */
    public string function compileJsonContains( required struct jsonPath ) {
        throw( type = "UnsupportedOperation", message = "This grammar does not support JSON containment" );
    }

    /**
     * Compiles a JSON path existence predicate.
     */
    public string function compileJsonExists( required struct jsonPath ) {
        throw( type = "UnsupportedOperation", message = "This grammar does not support JSON path existence" );
    }

    /**
     * Compiles JSON array length extraction.
     */
    public string function compileJsonLength( required struct jsonPath ) {
        throw( type = "UnsupportedOperation", message = "This grammar does not support JSON array lengths" );
    }

    /**
     * Allows grammars to serialize containment bindings where required.
     */
    public any function prepareJsonContainsBinding( any value ) {
        if ( isNull( arguments.value ) ) {
            return javacast( "null", "" );
        }
        if ( !isNull( arguments.value ) && !isSimpleValue( arguments.value ) ) {
            throw(
                type = "UnsupportedOperation",
                message = "This grammar only supports scalar JSON containment values"
            );
        }
        return arguments.value;
    }

    /**
     * Wraps the relational column portion of a JSON expression.
     */
    public string function wrapJsonColumn( required struct jsonPath ) {
        return wrapColumn( { type: "simple", value: arguments.jsonPath.column } );
    }

    /**
     * Builds a portable SQL/JSON path literal.
     */
    public string function buildJsonPath( required array path, numeric segmentCount ) {
        var pathSegmentCount = isNull( arguments.segmentCount ) ? arguments.path.len() : arguments.segmentCount;
        var compiledPath = "$";
        for ( var i = 1; i <= pathSegmentCount; i++ ) {
            var segment = arguments.path[ i ];
            if ( getUtils().isActuallyNumeric( segment ) ) {
                compiledPath &= "[#segment#]";
            } else {
                var escapedSegment = replace(
                    segment,
                    chr( 92 ),
                    chr( 92 ) & chr( 92 ),
                    "all"
                );
                escapedSegment = replace(
                    escapedSegment,
                    """",
                    chr( 92 ) & """",
                    "all"
                );
                compiledPath &= ".""#escapedSegment#""";
            }
        }
        return replace( compiledPath, "'", "''", "all" );
    }

    /**
     * Extracts the alias from a column. Returns the column if no alias is found.
     *
     * @column The column to extract the alias
     *
     * @return string
     */
    public string function extractAlias( required any column ) {
        if ( arguments.column.type == "raw" ) {
            arguments.column = trim( arguments.column.value.getSQL() );
        } else if ( arguments.column.type == "jsonPath" ) {
            if ( arguments.column.keyExists( "alias" ) ) {
                return arguments.column.alias;
            }
            if ( variables.nativeIdentifiers && arguments.column.value.path.isEmpty() ) {
                return variables.identifierParser.lastPart( arguments.column.value.column );
            }
            return arguments.column.value.path.isEmpty()
             ? listLast( arguments.column.value.column, "." )
             : arguments.column.value.path.last();
        } else {
            arguments.column = trim( arguments.column.value );
            if ( variables.nativeIdentifiers && findOneOf( """[`", arguments.column ) ) {
                var parsed = variables.identifierParser.parseAlias( arguments.column );
                return len( parsed.alias ) ? parsed.alias : variables.identifierParser.lastPart( parsed.name );
            }
        }

        var columnParts = explodeColumnAlias( arguments.column );
        if ( columnParts.alias != "" ) {
            return columnParts.alias;
        }

        return listLast( columnParts.column, "." );
    }

    /**
     * Splits a column expression from a trailing explicit or implicit alias.
     */
    private struct function explodeColumnAlias( required string column ) {
        var parts = { "alias": "", "column": trim( arguments.column ) };
        var matches = reFindNoCase(
            "^(.+?)\s+AS\s+(.+?)\s*$",
            parts.column,
            1,
            true
        );

        if ( matches.pos.len() < 3 || matches.pos[ 1 ] == 0 ) {
            matches = reFind(
                "^(.+?)\s+([^\s]+)\s*$",
                parts.column,
                1,
                true
            );
        }

        if ( matches.pos.len() >= 3 && matches.pos[ 1 ] > 0 ) {
            var alias = trim( mid( parts.column, matches.pos[ 3 ], matches.len[ 3 ] ) );
            if ( isValidColumnAlias( alias ) ) {
                parts.alias = alias;
                parts.column = trim( mid( parts.column, matches.pos[ 2 ], matches.len[ 2 ] ) );
            }
        }

        return parts;
    }

    /**
     * Rejects parenthesized SQL fragments mistaken for trailing aliases.
     */
    private boolean function isValidColumnAlias( required string alias ) {
        if ( len( arguments.alias ) >= 2 ) {
            var firstCharacter = left( arguments.alias, 1 );
            var lastCharacter = right( arguments.alias, 1 );
            if (
                ( firstCharacter == """" && lastCharacter == """" ) ||
                ( firstCharacter == chr( 96 ) && lastCharacter == chr( 96 ) ) ||
                ( firstCharacter == "[" && lastCharacter == "]" )
            ) {
                return true;
            }
        }
        return !reFind( "[()]", arguments.alias );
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

        if ( len( arguments.value ) == 0 ) {
            return arguments.value;
        }

        if ( arguments.value == "*" ) {
            return arguments.value;
        }

        var normalizedValue = toString( arguments.value );
        if ( variables.nativeIdentifiers ) {
            // An ordinary name needs neither delimiter parsing nor escaping.
            if (
                len(
                    spanIncluding( normalizedValue, "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_$" )
                ) == len( normalizedValue )
            ) {
                if ( variables.identifierFold == "lower" ) {
                    return """#lCase( normalizedValue )#""";
                }
                if ( variables.identifierFold == "upper" ) {
                    return """#uCase( normalizedValue )#""";
                }
                return """#normalizedValue#""";
            }
            if (
                len( normalizedValue ) > 2 && left( normalizedValue, 1 ) == """" && find( """", normalizedValue, 2 ) == len(
                    normalizedValue
                )
            ) {
                return normalizedValue;
            }
            normalizedValue = variables.identifierParser.resolve( normalizedValue, variables.identifierFold );
        } else if ( !find( """", normalizedValue ) ) {
            return """#normalizedValue#""";
        } else if (
            len( normalizedValue ) >= 2 &&
            left( normalizedValue, 1 ) == """" &&
            right( normalizedValue, 1 ) == """"
        ) {
            normalizedValue = mid( normalizedValue, 2, len( normalizedValue ) - 2 );
        }
        normalizedValue = replace( normalizedValue, """", """""", "all" );

        return """#normalizedValue#""";
    }

    /**
     * Parses and wraps a value from the Builder for use in a sql statement.
     *
     * @table The value to parse and wrap.
     *
     * @return string
     */
    public string function wrapAlias( required any value ) {
        return wrapValue( value );
    }

    function compileRaw( blueprint, commandParameters ) {
        return commandParameters[ "sql" ];
    }

    /*=========================================
    =            Blueprint: Create            =
    =========================================*/

    function compileCreate( required blueprint ) {
        try {
            var originalShouldWrapValues = getShouldWrapValues();
            if ( !isNull( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() ) ) {
                setShouldWrapValues( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() );
            }

            return "CREATE TABLE #wrapTable( blueprint.getTable() )# (#compileCreateBody( blueprint )#)";
        } finally {
            if ( !isNull( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() ) ) {
                setShouldWrapValues( originalShouldWrapValues );
            }
        }
    }

    function compileCreateBody( blueprint ) {
        return concatenate( [ compileCreateColumns( blueprint ), compileCreateIndexes( blueprint ) ], ", " );
    }

    function compileCreateColumns( required blueprint ) {
        var columns = [];
        for ( var column in arguments.blueprint.getColumns() ) {
            columns.append( compileCreateColumn( column, arguments.blueprint ) );
        }
        return columns.toList( ", " );
    }

    function compileCreateColumn( column, blueprint ) {
        if ( utils.isExpression( column ) ) {
            return column.getSql();
        }

        try {
            if ( !column.isColumn() ) {
                throw( message = "Not a Column" );
            }
        } catch ( any e ) {
            // exception happens when isColumn returns false or is not a method on the column object
            throw(
                type = "InvalidColumn",
                message = "Recieved a TableIndex instead of a Column when trying to create a Column.",
                detail = "Did you maybe try to add a column and a constraint in an ALTER clause at the same time? Split those up in to separate addColumn and addConstraint commands."
            );
        }

        return concatenate( [
            wrapColumn( { "type": "simple", "value": column.getName() } ),
            generateType( column, blueprint ),
            modifyUnsigned( column ),
            generateComputed( column ),
            generateNullConstraint( column ),
            generateUniqueConstraint( column, blueprint ),
            generateAutoIncrement( column, blueprint ),
            generateDefault( column, blueprint ),
            generateComment( column, blueprint )
        ] );
    }

    function generateNullConstraint( column ) {
        return column.getIsNullable() ? "" : "NOT NULL";
    }

    function generateUniqueConstraint( column, blueprint ) {
        return column.getIsUnique() ? "UNIQUE" : "";
    }

    function modifyUnsigned( column ) {
        return column.getIsUnsigned() ? "UNSIGNED" : "";
    }

    function generateComputed( column ) {
        if ( column.getComputedType() == "none" ) {
            return "";
        }

        return "GENERATED ALWAYS AS (#column.getComputedDefinition()#) " & (
            column.getComputedType() == "virtual" ? "VIRTUAL" : "STORED"
        );
    }

    function generateAutoIncrement( column, blueprint ) {
        return column.getAutoIncrement() ? "AUTO_INCREMENT" : "";
    }

    function generateDefault( column ) {
        if ( !column.getHasDefaultValue() ) {
            return "";
        }
        return "DEFAULT #wrapDefaultType( column )#";
    }

    /**
     * Determines whether a column's default is a textual SQL literal.
     */
    function shouldQuoteDefaultValue( required column ) {
        return listFindNoCase(
            "char,string,unicodeString,text,unicodeText,mediumText,unicodeMediumText,longText,unicodeLongText,GUID,UUID,enum",
            arguments.column.getType()
        ) > 0;
    }

    function generateComment( column ) {
        return column.getCommentValue() != "" ? "COMMENT #quoteStringLiteral( column.getCommentValue() )#" : "";
    }

    function compileAddComment( blueprint, commandParameters ) {
        return concatenate( [
            "COMMENT ON COLUMN",
            wrapColumn( { "type": "simple", "value": commandParameters.table & "." & commandParameters.column.getName() } ),
            "IS",
            quoteStringLiteral( commandParameters.column.getCommentValue() )
        ] );
    }

    /**
     * Quotes a value for use as a SQL string literal in generated DDL.
     */
    public string function quoteStringLiteral( required any value ) {
        return "'" & replace(
            toString( arguments.value ),
            "'",
            "''",
            "all"
        ) & "'";
    }

    /**
     * Places a standalone schema object in the same schema as its table.
     */
    public string function qualifyObjectNameForTable( required string table, required string objectName ) {
        if ( variables.nativeIdentifiers && findOneOf( """[`", arguments.table ) ) {
            var parts = variables.identifierParser.split( arguments.table, "." );
            parts[ parts.len() ] = arguments.objectName;
            return parts.toList( "." );
        }
        if ( listLen( arguments.table, "." ) == 1 ) {
            return arguments.objectName;
        }
        return listDeleteAt( arguments.table, listLen( arguments.table, "." ), "." ) & "." & arguments.objectName;
    }

    /*=====  End of Blueprint: Create  ======*/

    /*=======================================
    =            Blueprint: Drop            =
    =======================================*/

    function compileDrop( required blueprint ) {
        try {
            var originalShouldWrapValues = getShouldWrapValues();
            if ( !isNull( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() ) ) {
                setShouldWrapValues( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() );
            }

            return concatenate( [ "DROP TABLE", generateIfExists( blueprint ), wrapTable( blueprint.getTable() ) ] );
        } finally {
            if ( !isNull( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() ) ) {
                setShouldWrapValues( originalShouldWrapValues );
            }
        }
    }

    function compileTruncate( required blueprint ) {
        try {
            var originalShouldWrapValues = getShouldWrapValues();
            if ( !isNull( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() ) ) {
                setShouldWrapValues( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() );
            }

            return concatenate( [ "TRUNCATE TABLE", generateIfExists( blueprint ), wrapTable( blueprint.getTable() ) ] );
        } finally {
            if ( !isNull( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() ) ) {
                setShouldWrapValues( originalShouldWrapValues );
            }
        }
    }

    function generateIfExists( blueprint ) {
        return blueprint.getIfExists() ? "IF EXISTS" : "";
    }

    function compileDropAllObjects( struct options = {}, string schema = "", SchemaBuilder sb ) {
        throw(
            type = "UnsupportedOperation",
            message = "This database grammar does not support this operation",
            detail = "compileDropAllObjects"
        );
    }

    function compileEnableForeignKeyConstraints() {
        throw(
            type = "UnsupportedOperation",
            message = "This database grammar does not support this operation",
            detail = "compileEnableForeignKeyConstraints"
        );
    }

    function compileDisableForeignKeyConstraints() {
        throw(
            type = "UnsupportedOperation",
            message = "This database grammar does not support this operation",
            detail = "compileDisableForeignKeyConstraints"
        );
    }

    /*=====  End of Blueprint: Drop  ======*/

    /*========================================
    =            Blueprint: Alter            =
    ========================================*/

    function compileAddColumn( blueprint, commandParameters ) {
        var existingIndexes = blueprint.getIndexes();
        try {
            var originalShouldWrapValues = getShouldWrapValues();
            if ( !isNull( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() ) ) {
                setShouldWrapValues( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() );
            }

            blueprint.setIndexes( [] );

            var body = concatenate(
                [ compileCreateColumn( commandParameters.column, blueprint ), compileCreateIndexes( blueprint ) ],
                ", "
            );

            return concatenate( [
                "ALTER TABLE",
                wrapTable( blueprint.getTable() ),
                "ADD",
                body
            ] );
        } finally {
            blueprint.setIndexes( existingIndexes );
            if ( !isNull( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() ) ) {
                setShouldWrapValues( originalShouldWrapValues );
            }
        }
    }

    function compileDropColumn( blueprint, commandParameters ) {
        try {
            var originalShouldWrapValues = getShouldWrapValues();
            if ( !isNull( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() ) ) {
                setShouldWrapValues( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() );
            }

            if ( isSimpleValue( commandParameters.name ) ) {
                return concatenate( [
                    "ALTER TABLE",
                    wrapTable( blueprint.getTable() ),
                    "DROP COLUMN",
                    wrapColumn( { "type": "simple", "value": commandParameters.name } )
                ] );
            } else {
                return concatenate( [
                    "ALTER TABLE",
                    wrapTable( blueprint.getTable() ),
                    "DROP COLUMN",
                    wrapColumn( { "type": "simple", "value": commandParameters.name.getName() } )
                ] );
            }
        } finally {
            if ( !isNull( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() ) ) {
                setShouldWrapValues( originalShouldWrapValues );
            }
        }
    }

    function compileRenameTable( blueprint, commandParameters ) {
        try {
            var originalShouldWrapValues = getShouldWrapValues();
            if ( !isNull( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() ) ) {
                setShouldWrapValues( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() );
            }

            return concatenate( [
                "ALTER TABLE",
                wrapTable( blueprint.getTable() ),
                "RENAME TO",
                wrapTable( commandParameters.to )
            ] );
        } finally {
            if ( !isNull( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() ) ) {
                setShouldWrapValues( originalShouldWrapValues );
            }
        }
    }

    function compileRenameColumn( blueprint, commandParameters ) {
        try {
            var originalShouldWrapValues = getShouldWrapValues();
            if ( !isNull( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() ) ) {
                setShouldWrapValues( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() );
            }

            return concatenate( [
                "ALTER TABLE",
                wrapTable( blueprint.getTable() ),
                "CHANGE",
                wrapColumn( { "type": "simple", "value": commandParameters.from } ),
                compileCreateColumn( commandParameters.to, blueprint )
            ] );
        } finally {
            if ( !isNull( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() ) ) {
                setShouldWrapValues( originalShouldWrapValues );
            }
        }
    }

    function compileRenameConstraint( blueprint, commandParameters ) {
        try {
            var originalShouldWrapValues = getShouldWrapValues();
            if ( !isNull( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() ) ) {
                setShouldWrapValues( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() );
            }

            return concatenate( [
                "ALTER TABLE",
                wrapTable( blueprint.getTable() ),
                "RENAME INDEX",
                wrapColumn( { "type": "simple", "value": commandParameters.from } ),
                "TO",
                wrapColumn( { "type": "simple", "value": commandParameters.to } )
            ] );
        } finally {
            if ( !isNull( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() ) ) {
                setShouldWrapValues( originalShouldWrapValues );
            }
        }
    }

    function compileModifyColumn( blueprint, commandParameters ) {
        try {
            var originalShouldWrapValues = getShouldWrapValues();
            if ( !isNull( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() ) ) {
                setShouldWrapValues( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() );
            }

            return concatenate( [
                "ALTER TABLE",
                wrapTable( blueprint.getTable() ),
                "CHANGE",
                wrapColumn( { "type": "simple", "value": commandParameters.from } ),
                compileCreateColumn( commandParameters.to, blueprint )
            ] );
        } finally {
            if ( !isNull( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() ) ) {
                setShouldWrapValues( originalShouldWrapValues );
            }
        }
    }

    /*=====  End of Blueprint: Alter  ======*/

    /*===================================
    =            Constraints            =
    ===================================*/

    function compileAddConstraint( blueprint, commandParameters ) {
        try {
            var originalShouldWrapValues = getShouldWrapValues();
            if ( !isNull( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() ) ) {
                setShouldWrapValues( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() );
            }

            var index = commandParameters.index;
            var constraint = invoke( this, "index#index.getType()#", { index: index } );
            return "ALTER TABLE #wrapTable( blueprint.getTable() )# ADD #constraint#";
        } finally {
            if ( !isNull( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() ) ) {
                setShouldWrapValues( originalShouldWrapValues );
            }
        }
    }

    function compileDropConstraint( blueprint, commandParameters ) {
        try {
            var originalShouldWrapValues = getShouldWrapValues();
            if ( !isNull( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() ) ) {
                setShouldWrapValues( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() );
            }

            return "ALTER TABLE #wrapTable( blueprint.getTable() )# DROP INDEX #wrapValue( commandParameters.name )#";
        } finally {
            if ( !isNull( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() ) ) {
                setShouldWrapValues( originalShouldWrapValues );
            }
        }
    }

    function compileDropIndex( blueprint, commandParameters ) {
        try {
            var originalShouldWrapValues = getShouldWrapValues();
            if ( !isNull( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() ) ) {
                setShouldWrapValues( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() );
            }

            return "ALTER TABLE #wrapTable( blueprint.getTable() )# DROP INDEX #wrapValue( commandParameters.name )#";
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

            return "ALTER TABLE #wrapTable( blueprint.getTable() )# DROP CONSTRAINT #wrapValue( commandParameters.name )#";
        } finally {
            if ( !isNull( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() ) ) {
                setShouldWrapValues( originalShouldWrapValues );
            }
        }
    }

    /*=====  End of Constraints  ======*/

    /*====================================
    =            Column Types            =
    ====================================*/

    function generateType( column, blueprint ) {
        return invoke( this, "type#column.getType()#", { column: column, blueprint: blueprint } );
    }

    function typeBigInteger( column ) {
        return concatenate( [ "BIGINT", isNull( column.getPrecision() ) ? "" : "(#column.getPrecision()#)" ], "" );
    }

    function typeBinary( column ) {
        return "BLOB";
    }

    function typeBit( column ) {
        return "BIT(#column.getLength()#)";
    }

    function typeBoolean( column ) {
        return "TINYINT(1)";
    }

    public string function getBooleanSqlType() {
        return "TINYINT";
    }

    public any function convertBooleanValue( required any value ) {
        return arguments.value ? 1 : 0;
    }

    function convertToBooleanType( any value ) {
        return {
            "value": isNull( value ) ? javacast( "null", "" ) : convertBooleanValue( value ),
            "cfsqltype": getBooleanSqlType(),
            "sqltype": getBooleanSqlType()
        };
    }

    function typeChar( column ) {
        return "CHAR(#column.getLength()#)";
    }

    function typeDate( column ) {
        return "DATE";
    }

    function typeDatetime( column ) {
        return "DATETIME";
    }

    function typeDatetimeTz( column ) {
        return typeDatetime( column );
    }

    function typeDecimal( column ) {
        return "DECIMAL(#column.getLength()#,#column.getPrecision()#)";
    }

    function typeEnum( column ) {
        var quotedValues = [];
        for ( var value in arguments.column.getValues() ) {
            quotedValues.append( quoteStringLiteral( value ) );
        }
        var values = quotedValues.toList( ", " );
        return "ENUM(#values#)";
    }

    function typeFloat( column ) {
        return "FLOAT(#column.getLength()#,#column.getPrecision()#)";
    }

    function typeGUID( column ) {
        return typeChar( column );
    }

    function typeInteger( column ) {
        return concatenate( [ "INTEGER", isNull( column.getPrecision() ) ? "" : "(#column.getPrecision()#)" ], "" );
    }

    function typeJson( column ) {
        return "TEXT";
    }

    function typeJsonb( column ) {
        return "TEXT";
    }

    function typeLongText( column ) {
        return "TEXT";
    }

    function typeMoney( column ) {
        return typeInteger( column );
    }

    function typeSmallMoney( column ) {
        return typeInteger( column );
    }

    function typeUnicodeLongText( column ) {
        return "TEXT";
    }

    function typeUUID( column ) {
        return typeChar( column );
    }

    function typeLineString( column ) {
        return "GEOGRAPHY";
    }

    function typeMediumInteger( column ) {
        return concatenate( [ "MEDIUMINT", isNull( column.getPrecision() ) ? "" : "(#column.getPrecision()#)" ], "" );
    }

    function typeMediumText( column ) {
        return "TEXT";
    }

    function typeUnicodeMediumText( column ) {
        return "TEXT";
    }

    function typePoint( column ) {
        return "GEOGRAPHY";
    }

    function typePolygon( column ) {
        return "GEOGRAPHY";
    }

    function typeSmallInteger( column ) {
        return concatenate( [ "SMALLINT", isNull( column.getPrecision() ) ? "" : "(#column.getPrecision()#)" ], "" );
    }

    function typeString( column ) {
        return "VARCHAR(#column.getLength()#)";
    }

    function typeUnicodeString( column ) {
        return "NVARCHAR(#column.getLength()#)";
    }

    function typeText( column ) {
        return "TEXT";
    }

    function typeUnicodeText( column ) {
        return "TEXT";
    }

    function typeTime( column ) {
        return "TIME";
    }

    function typeTimeTz( column ) {
        return "TIME";
    }

    function typeTimestamp( column ) {
        return "TIMESTAMP#isNull( column.getPrecision() ) ? "" : "(#column.getPrecision()#)"#";
    }

    function typeTimestampTz( column ) {
        return typeTimestamp( column );
    }

    function typeTinyInteger( column ) {
        return concatenate( [ "TINYINT", isNull( column.getPrecision() ) ? "" : "(#column.getPrecision()#)" ], "" );
    }

    /*=====  End of Column Types  ======*/

    /*===================================
    =               Views               =
    ===================================*/

    function compileCreateView( blueprint, commandParameters ) {
        try {
            var originalShouldWrapValues = getShouldWrapValues();
            if ( !isNull( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() ) ) {
                setShouldWrapValues( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() );
            }

            var query = commandParameters[ "query" ];
            return "CREATE VIEW #wrapTable( blueprint.getTable() )# AS (#compileSelect( query )#)";
        } finally {
            if ( !isNull( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() ) ) {
                setShouldWrapValues( originalShouldWrapValues );
            }
        }
    }

    function compileAlterView( blueprint, commandParameters ) {
        try {
            var originalShouldWrapValues = getShouldWrapValues();
            if ( !isNull( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() ) ) {
                setShouldWrapValues( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() );
            }

            return [
                compileDropView( blueprint, commandParameters ),
                compileCreateView( blueprint, commandParameters )
            ];
        } finally {
            if ( !isNull( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() ) ) {
                setShouldWrapValues( originalShouldWrapValues );
            }
        }
    }

    function compileDropView( blueprint, commandParameters ) {
        try {
            var originalShouldWrapValues = getShouldWrapValues();
            if ( !isNull( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() ) ) {
                setShouldWrapValues( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() );
            }

            return "DROP VIEW #wrapTable( blueprint.getTable() )#";
        } finally {
            if ( !isNull( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() ) ) {
                setShouldWrapValues( originalShouldWrapValues );
            }
        }
    }

    function compileCreateAs( blueprint, commandParameters ) {
        try {
            var originalShouldWrapValues = getShouldWrapValues();
            if ( !isNull( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() ) ) {
                setShouldWrapValues( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() );
            }

            var query = commandParameters[ "query" ];
            return "CREATE TABLE #wrapTable( blueprint.getTable() )# AS (#compileSelect( query )#)";
        } finally {
            if ( !isNull( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() ) ) {
                setShouldWrapValues( originalShouldWrapValues );
            }
        }
    }

    /*===================================
    =            Index Types            =
    ===================================*/

    function compileCreateIndexes( blueprint ) {
        try {
            var originalShouldWrapValues = getShouldWrapValues();
            if ( !isNull( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() ) ) {
                setShouldWrapValues( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() );
            }

            var compiledIndexes = [];
            for ( var index in arguments.blueprint.getIndexes() ) {
                var compiledIndex = invoke(
                    this,
                    "index#index.getType()#",
                    { index: index, blueprint: arguments.blueprint }
                );
                if ( compiledIndex != "" ) {
                    compiledIndexes.append( compiledIndex );
                }
            }
            return compiledIndexes.toList( ", " );
        } finally {
            if ( !isNull( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() ) ) {
                setShouldWrapValues( originalShouldWrapValues );
            }
        }
    }

    function compileAddIndex( blueprint, commandParameters ) {
        try {
            var originalShouldWrapValues = getShouldWrapValues();
            if ( !isNull( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() ) ) {
                setShouldWrapValues( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() );
            }

            var wrappedColumns = [];
            for ( var column in commandParameters.index.getColumns() ) {
                column = isSimpleValue( column ) ? column : column.getName();
                wrappedColumns.append( wrapValue( column ) );
            }
            var columnList = wrappedColumns.toList( ", " );

            return concatenate( [
                "CREATE INDEX",
                wrapValue( commandParameters.index.getName() ),
                "ON",
                wrapTable( commandParameters.table ),
                "(#columnList#)"
            ] );
        } finally {
            if ( !isNull( arguments.blueprint.getSchemaBuilder().getShouldWrapValues() ) ) {
                setShouldWrapValues( originalShouldWrapValues );
            }
        }
    }

    function indexBasic( index, blueprint ) {
        var wrappedColumns = [];
        for ( var column in arguments.index.getColumns() ) {
            wrappedColumns.append( wrapColumn( { "type": "simple", "value": column } ) );
        }
        var columnsString = wrappedColumns.toList( ", " );
        return "INDEX #wrapValue( arguments.index.getName() )# (#columnsString#)";
    }

    function indexForeign( index ) {
        // FOREIGN KEY ("country_id") REFERENCES countries ("id") ON DELETE CASCADE
        var wrappedKeys = [];
        for ( var key in arguments.index.getForeignKey() ) {
            wrappedKeys.append( wrapColumn( { "type": "simple", "value": key } ) );
        }
        var keys = wrappedKeys.toList( ", " );
        var wrappedReferences = [];
        for ( var column in arguments.index.getColumns() ) {
            wrappedReferences.append( wrapColumn( { "type": "simple", "value": column } ) );
        }
        var references = wrappedReferences.toList( ", " );
        return concatenate( [
            "CONSTRAINT #wrapValue( arguments.index.getName() )#",
            "FOREIGN KEY (#keys#)",
            "REFERENCES #wrapTable( arguments.index.getTable() )# (#references#)",
            "ON UPDATE #uCase( arguments.index.getOnUpdateAction() )#",
            "ON DELETE #uCase( arguments.index.getOnDeleteAction() )#"
        ] );
    }

    function indexPrimary( index ) {
        var wrappedReferences = [];
        for ( var column in arguments.index.getColumns() ) {
            wrappedReferences.append( wrapColumn( { "type": "simple", "value": column } ) );
        }
        var references = wrappedReferences.toList( ", " );
        return "CONSTRAINT #wrapValue( arguments.index.getName() )# PRIMARY KEY (#references#)";
    }

    function indexUnique( index ) {
        var wrappedReferences = [];
        for ( var column in arguments.index.getColumns() ) {
            wrappedReferences.append( wrapColumn( { "type": "simple", "value": column } ) );
        }
        var references = wrappedReferences.toList( ", " );
        return "CONSTRAINT #wrapValue( arguments.index.getName() )# UNIQUE (#references#)";
    }

    function indexCheck( index ) {
        var column = arguments.index.getColumns()[ 1 ];
        var quotedValues = [];
        for ( var val in column.getValues() ) {
            quotedValues.append( quoteStringLiteral( val ) );
        }
        var values = quotedValues.toList( ", " );
        return concatenate( [
            "CONSTRAINT",
            wrapValue( arguments.index.getName() ),
            "CHECK",
            "(#wrapValue( column.getName() )# IN (#values#))"
        ] );
    }

    /*=====  End of Index Types  ======*/

    /**
     * Prepares an identifier for use as a schema catalog lookup binding.
     * Grammars with case-sensitive catalogs can override this method.
     *
     * @identifier The table, column, or schema identifier to prepare.
     *
     * @return The identifier value to bind to the catalog query.
     */
    public string function prepareSchemaIdentifierForLookup( required string identifier ) {
        if ( variables.nativeIdentifiers ) {
            return variables.identifierParser.resolve( arguments.identifier, variables.identifierFold );
        }
        return arguments.identifier;
    }

    /** Physical names from the catalog are already resolved, even when they contain periods. */
    public string function quoteCatalogIdentifier( required string value ) {
        return """" & replace( arguments.value, """", """""", "all" ) & """";
    }

    /** System tables must not inherit the application's table prefix. */
    public string function wrapCatalogTable( required string table ) {
        return variables.nativeIdentifiers ? wrapColumn( { type: "simple", value: arguments.table } ) : wrapTable(
            arguments.table
        );
    }

    function compileTableExists( tableName, schemaName = "" ) {
        var sql = "SELECT 1 FROM #wrapCatalogTable( "information_schema.tables" )# WHERE #wrapColumn( { "type": "simple", "value": "table_name" } )# = ?";
        if ( schemaName != "" ) {
            sql &= " AND #wrapColumn( { "type": "simple", "value": "table_schema" } )# = ?";
        }
        return sql;
    }

    function compileColumnExists( table, column, schema = "" ) {
        var sql = "SELECT 1 FROM #wrapCatalogTable( "information_schema.columns" )# WHERE #wrapColumn( { "type": "simple", "value": "table_name" } )# = ? AND #wrapColumn( { "type": "simple", "value": "column_name" } )# = ?";
        if ( schema != "" ) {
            sql &= " AND #wrapColumn( { "type": "simple", "value": "table_schema" } )# = ?";
        }
        return sql;
    }

    function compileAddType() {
        return "";
    }

    function getShouldWrapValues() {
        var context = variables.shouldWrapValuesContext.get();
        if ( !isNull( local.context ) && !context.isEmpty() ) {
            return context.last();
        }
        if ( isNull( variables.shouldWrapValues ) ) {
            throw( type = "InvalidState", message = "The shouldWrapValues property has not been set." );
        }
        return variables.shouldWrapValues;
    }

    function setShouldWrapValues( required boolean shouldWrap ) {
        if ( isNull( arguments.shouldWrap ) ) {
            throw( type = "InvalidState", message = "The shouldWrapValues property has not been set." );
        }
        var context = variables.shouldWrapValuesContext.get();
        if ( !isNull( local.context ) && !context.isEmpty() ) {
            context[ context.len() ] = arguments.shouldWrap;
        } else {
            variables.shouldWrapValues = arguments.shouldWrap;
        }
        return this;
    }

    /**
     * Adds a wrapping preference isolated to the current thread.
     * Each call must be paired with `popShouldWrapValuesContext`.
     *
     * @shouldWrap The wrapping preference, or null to use the current grammar preference.
     */
    public void function pushShouldWrapValuesContext( any shouldWrap ) {
        var context = variables.shouldWrapValuesContext.get();
        if ( isNull( local.context ) ) {
            context = [];
            variables.shouldWrapValuesContext.set( context );
        }

        context.append( isNull( arguments.shouldWrap ) ? getShouldWrapValues() : arguments.shouldWrap );
        variables.shouldWrapValuesContext.set( context );
    }

    /**
     * Removes the current thread's wrapping preference.
     */
    public void function popShouldWrapValuesContext() {
        var context = variables.shouldWrapValuesContext.get();
        if ( isNull( local.context ) || context.isEmpty() ) {
            throw( type = "InvalidState", message = "There is no shouldWrapValues context to remove." );
        }

        context.deleteAt( context.len() );
        if ( context.isEmpty() ) {
            variables.shouldWrapValuesContext.remove();
        } else {
            variables.shouldWrapValuesContext.set( context );
        }
    }

    /**
     * Runs a compiler callback with a wrapping preference isolated to the current thread.
     * Nested compiler calls restore the previous preference when they complete.
     *
     * @shouldWrap The wrapping preference, or null to use the current grammar preference.
     * @callback   The compiler callback to run.
     */
    public any function withShouldWrapValuesContext( any shouldWrap, required function callback ) {
        pushShouldWrapValuesContext( arguments.shouldWrap );
        try {
            return arguments.callback();
        } finally {
            popShouldWrapValuesContext();
        }
    }

}
