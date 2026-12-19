use "json"
use "promises"
use req = "request"
use ut = "uri/template"

type IssueCommentOrError is (IssueComment | req.RequestError)

class val IssueComment
  """
  A comment on a GitHub issue.
  `user` is `None` when the response omits it or nulls it; `created_at`
  is `None` under the same rule.
  """
  let _creds: req.Credentials
  let body: String
  let url: String
  let html_url: String
  let issue_url: String
  let user: (User | None)
  let created_at: (String | None)

  new val create(
    creds: req.Credentials,
    body': String,
    url': String,
    html_url': String,
    issue_url': String,
    user': (User | None) = None,
    created_at': (String | None) = None)
  =>
    _creds = creds
    body = body'
    url = url'
    html_url = html_url'
    issue_url = issue_url'
    user = user'
    created_at = created_at'

primitive CreateIssueComment
  """
  Creates a new comment on an issue.
  """
  fun apply(
    owner: String,
    repo: String,
    number: I64,
    comment: String,
    creds: req.Credentials): Promise[IssueCommentOrError]
  =>
    _apply_at("https://api.github.com", owner, repo, number, comment, creds)

  fun _apply_at(
    base_url: String,
    owner: String,
    repo: String,
    number: I64,
    comment: String,
    creds: req.Credentials): Promise[IssueCommentOrError]
  =>
    let u = IssueCommentsURL._at(base_url, owner, repo, number)

    match \exhaustive\ u
    | let u': String =>
      by_url(u', comment, creds)
    | let e: ut.URITemplateParseError =>
      Promise[IssueCommentOrError] .> apply(
        req.InvalidURL(e.message))
    end

  fun by_url(
    url: String,
    comment: String,
    creds: req.Credentials): Promise[IssueCommentOrError]
  =>
    """
    Creates a comment at the given URL.
    """
    let p = Promise[IssueCommentOrError]
    let r = req.ResultReceiver[IssueComment](p, IssueCommentJSONConverter)

    let json = JSONObject.update("body", comment).print()
    req.JSONRequester.post(
      creds, url, consume json, r)
    p

primitive GetIssueComments
  """
  Fetches the comments on an issue as a paginated list.
  """
  fun apply(
    owner: String,
    repo: String,
    number: I64,
    creds: req.Credentials)
    : Promise[(PaginatedList[IssueComment] | req.RequestError)]
  =>
    _apply_at("https://api.github.com", owner, repo, number, creds)

  fun _apply_at(
    base_url: String,
    owner: String,
    repo: String,
    number: I64,
    creds: req.Credentials)
    : Promise[(PaginatedList[IssueComment] | req.RequestError)]
  =>
    let u = IssueCommentsURL._at(base_url, owner, repo, number)

    match \exhaustive\ u
    | let u': String =>
      by_url(u', creds)
    | let e: ut.URITemplateParseError =>
      Promise[(PaginatedList[IssueComment] | req.RequestError)] .> apply(
        req.InvalidURL(e.message))
    end

  fun by_url(
    url: String,
    creds: req.Credentials
  ): Promise[(PaginatedList[IssueComment] | req.RequestError)]
  =>
    """
    Fetches issue comments from a URL as a paginated list.
    """
    let plc =
      PaginatedListJSONConverter[IssueComment](IssueCommentJSONConverter)
    let p = Promise[(PaginatedList[IssueComment] | req.RequestError)]
    let r = PaginatedResultReceiver[IssueComment](p, plc)

    req.LinkedJSONRequester(creds, url, r)
    p

primitive IssueCommentsURL
  """
  Builds the URL for an issue's comments endpoint from owner, repo,
  and issue number.
  """
  fun apply(
    owner: String,
    repo: String,
    number: I64
  ): (String | ut.URITemplateParseError)
  =>
    _at("https://api.github.com", owner, repo, number)

  fun _at(
    base_url: String,
    owner: String,
    repo: String,
    number: I64
  ): (String | ut.URITemplateParseError)
  =>
    match \exhaustive\ ut.URITemplateParse(
      base_url + "/repos" +
      "{/owner}{/repo}/issues{/number}/comments")
    | let tpl: ut.URITemplate =>
      let vars = ut.URITemplateVariables
        .> set("owner", owner)
        .> set("repo", repo)
        .> set("number", number.string())
      tpl.expand(vars)
    | let e: ut.URITemplateParseError =>
      e
    end

primitive IssueCommentJSONConverter is
  req.JSONConverter[IssueComment]
  """
  Converts a JSON object into an IssueComment.
  """
  fun apply(
    json: JSONNav,
    creds: req.Credentials): IssueComment ?
  =>
    """
    Builds an IssueComment from its JSON representation.
    """
    let body = json("body").as_string()?
    let url = json("url").as_string()?
    let html_url = json("html_url").as_string()?
    let issue_url = json("issue_url").as_string()?
    let user_json = json("user")
    let user =
      if _JSONAbsentOrNull(user_json) then
        None
      else
        UserJSONConverter(user_json, creds)?
      end
    let created_at_json = json("created_at")
    let created_at =
      if _JSONAbsentOrNull(created_at_json) then
        None
      else
        created_at_json.as_string()?
      end

    IssueComment(
      creds, body, url, html_url, issue_url, user, created_at)
