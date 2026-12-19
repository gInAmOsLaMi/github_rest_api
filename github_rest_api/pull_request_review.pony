use "json"
use "promises"
use req = "request"
use ut = "uri/template"

type PullRequestReviewOrError is (PullRequestReview | req.RequestError)

class val PullRequestReview
  """
  A review submitted on a GitHub pull request. `state` is one of the
  GitHub review states (`APPROVED`, `CHANGES_REQUESTED`, `COMMENTED`,
  `DISMISSED`, `PENDING`). `user`, `body`, and `submitted_at` are `None`
  when the response omits them or nulls them; pending reviews carry a
  `null` `submitted_at`.
  """
  let _creds: req.Credentials
  let id: I64
  let user: (User | None)
  let state: String
  let body: (String | None)
  let submitted_at: (String | None)
  let html_url: String
  let pull_request_url: String

  new val create(
    creds: req.Credentials,
    id': I64,
    user': (User | None),
    state': String,
    body': (String | None),
    submitted_at': (String | None),
    html_url': String,
    pull_request_url': String)
  =>
    _creds = creds
    id = id'
    user = user'
    state = state'
    body = body'
    submitted_at = submitted_at'
    html_url = html_url'
    pull_request_url = pull_request_url'

primitive GetPullRequestReviews
  """
  Fetches the reviews on a pull request as a paginated list.
  """
  fun apply(
    owner: String,
    repo: String,
    number: I64,
    creds: req.Credentials)
    : Promise[(PaginatedList[PullRequestReview] | req.RequestError)]
  =>
    _apply_at("https://api.github.com", owner, repo, number, creds)

  fun _apply_at(
    base_url: String,
    owner: String,
    repo: String,
    number: I64,
    creds: req.Credentials)
    : Promise[(PaginatedList[PullRequestReview] | req.RequestError)]
  =>
    let u = PullRequestReviewsURL._at(base_url, owner, repo, number)

    match \exhaustive\ u
    | let u': String =>
      by_url(u', creds)
    | let e: ut.URITemplateParseError =>
      Promise[
        (PaginatedList[PullRequestReview] | req.RequestError)] .> apply(
        req.InvalidURL(e.message))
    end

  fun by_url(
    url: String,
    creds: req.Credentials
  ): Promise[(PaginatedList[PullRequestReview] | req.RequestError)]
  =>
    """
    Fetches pull request reviews from a URL as a paginated list.
    """
    let plc = PaginatedListJSONConverter[PullRequestReview](
      PullRequestReviewJSONConverter)
    let p = Promise[
      (PaginatedList[PullRequestReview] | req.RequestError)]
    let r = PaginatedResultReceiver[PullRequestReview](p, plc)

    req.LinkedJSONRequester(creds, url, r)
    p

primitive PullRequestReviewsURL
  """
  Builds the URL for a pull request's reviews endpoint from owner, repo,
  and pull request number.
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
      "{/owner}{/repo}/pulls{/number}/reviews")
    | let tpl: ut.URITemplate =>
      let vars = ut.URITemplateVariables
        .> set("owner", owner)
        .> set("repo", repo)
        .> set("number", number.string())
      tpl.expand(vars)
    | let e: ut.URITemplateParseError =>
      e
    end

primitive PullRequestReviewJSONConverter is
  req.JSONConverter[PullRequestReview]
  """
  Converts a JSON object from the reviews API into a PullRequestReview.
  Treats absent or null `user`, `body`, and `submitted_at` as `None`, and
  raises an error when any of them has another JSON type.
  """
  fun apply(
    json: JSONNav,
    creds: req.Credentials): PullRequestReview ?
  =>
    """
    Builds a PullRequestReview from its JSON representation.
    """
    let id = json("id").as_i64()?
    let state = json("state").as_string()?
    let html_url = json("html_url").as_string()?
    let pull_request_url = json("pull_request_url").as_string()?

    let user_json = json("user")
    let user =
      if _JSONAbsentOrNull(user_json) then
        None
      else
        UserJSONConverter(user_json, creds)?
      end
    let body = _OptionalString(json("body"))?
    let submitted_at = _OptionalString(json("submitted_at"))?

    PullRequestReview(
      creds, id, user, state, body, submitted_at, html_url,
      pull_request_url)

primitive \nodoc\ _OptionalString
  """
  Returns the string, or None when the value is absent or null. Raises on
  any other JSON type.
  """
  fun apply(json: JSONNav): (String | None) ? =>
    if _JSONAbsentOrNull(json) then
      None
    else
      json.as_string()?
    end
